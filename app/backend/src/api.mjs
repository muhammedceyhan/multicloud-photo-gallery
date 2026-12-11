// REST API behind API Gateway (HTTP API). API Gateway's JWT authorizer has
// already validated the Entra ID token (signature, issuer, audience, expiry,
// scope Photos.ReadWrite); this handler only reads the verified claims.
import { randomUUID } from 'node:crypto';
import { GetObjectCommand, PutObjectCommand, DeleteObjectsCommand } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { s3, bucket, photosOf } from './lib/clients.mjs';
import { validateNewPhoto, originalKey, thumbnailKey, userIdFromClaims } from './lib/photos.mjs';

const json = (statusCode, body) => ({
  statusCode,
  headers: { 'content-type': 'application/json' },
  body: body === undefined ? '' : JSON.stringify(body),
});

const presignGet = (key) => getSignedUrl(s3, new GetObjectCommand({ Bucket: bucket, Key: key }), { expiresIn: 900 });

function parseBody(event) {
  if (!event.body) return null;
  const raw = event.isBase64Encoded ? Buffer.from(event.body, 'base64').toString() : event.body;
  try {
    return JSON.parse(raw);
  } catch {
    return null;
  }
}

// GET /photos - the signed-in user's photos, newest first.
async function listPhotos(userId) {
  const snap = await (await photosOf(userId)).orderBy('createdAt', 'desc').get();
  const photos = snap.docs.map((d) => d.data()).filter((p) => p.status !== 'uploading');
  return json(
    200,
    await Promise.all(
      photos.map(async (p) => ({
        ...p,
        url: await presignGet(p.originalKey),
        thumbnailUrl: p.status === 'ready' ? await presignGet(p.thumbnailKey) : null,
      })),
    ),
  );
}

// POST /photos - creates the record and returns a 5-minute pre-signed S3 PUT URL.
async function createPhoto(userId, name, event) {
  const { value, error } = validateNewPhoto(parseBody(event));
  if (error) return json(400, { error });

  const id = randomUUID();
  const photo = {
    id,
    userId,
    owner: name ?? null,
    fileName: value.fileName,
    caption: value.caption,
    contentType: value.contentType,
    size: value.size,
    originalKey: originalKey(userId, id, value.contentType),
    thumbnailKey: thumbnailKey(userId, id),
    status: 'uploading', // -> 'processing' (browser finished PUT) -> 'ready' (thumbnail Lambda)
    createdAt: new Date().toISOString(),
  };
  await (await photosOf(userId)).doc(id).set(photo);

  const uploadUrl = await getSignedUrl(
    s3,
    new PutObjectCommand({ Bucket: bucket, Key: photo.originalKey, ContentType: photo.contentType }),
    { expiresIn: 300 },
  );
  return json(201, { photo, uploadUrl });
}

// POST /photos/{id}/uploaded - the browser confirms the S3 PUT succeeded.
async function confirmUpload(userId, id) {
  const ref = (await photosOf(userId)).doc(id);
  const found = await ref.firestore.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return false;
    // Only move forward from 'uploading'; the thumbnail may already be 'ready'.
    if (snap.get('status') === 'uploading') tx.update(ref, { status: 'processing' });
    return true;
  });
  return found ? json(204) : json(404, { error: 'Not found' });
}

// DELETE /photos/{id}
async function deletePhoto(userId, id) {
  const ref = (await photosOf(userId)).doc(id);
  const snap = await ref.get();
  if (!snap.exists) return json(404, { error: 'Not found' });

  const { originalKey: o, thumbnailKey: t } = snap.data();
  await s3.send(new DeleteObjectsCommand({ Bucket: bucket, Delete: { Objects: [{ Key: o }, { Key: t }] } }));
  await ref.delete();
  return json(204);
}

export async function handler(event) {
  const claims = event.requestContext?.authorizer?.jwt?.claims;
  const userId = userIdFromClaims(claims);
  if (!userId) return json(401, { error: 'Unauthorized' });
  const id = event.pathParameters?.id;

  try {
    switch (event.routeKey) {
      case 'GET /photos':
        return await listPhotos(userId);
      case 'POST /photos':
        return await createPhoto(userId, claims.name, event);
      case 'POST /photos/{id}/uploaded':
        return await confirmUpload(userId, id);
      case 'DELETE /photos/{id}':
        return await deletePhoto(userId, id);
      default:
        return json(404, { error: 'Not found' });
    }
  } catch (err) {
    console.error(err);
    return json(500, { error: 'Internal server error' });
  }
}
