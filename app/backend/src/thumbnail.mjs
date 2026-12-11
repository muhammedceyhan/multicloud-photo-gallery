// Triggered by S3 ObjectCreated events on uploads/ (event-driven, not HTTP).
// Builds a 320 px WebP thumbnail, stores it under thumbnails/ and marks the
// photo as ready in Firestore on Google Cloud.
import { GetObjectCommand, PutObjectCommand } from '@aws-sdk/client-s3';
import sharp from 'sharp';
import { s3, photosOf } from './lib/clients.mjs';
import { parseOriginalKey, thumbnailKey } from './lib/photos.mjs';

const NOT_FOUND = 5; // gRPC status: the photo was deleted meanwhile

async function updatePhoto(ref, fields) {
  try {
    await ref.update(fields);
  } catch (err) {
    if (err.code !== NOT_FOUND) throw err;
  }
}

async function processRecord(record) {
  const bucket = record.s3.bucket.name;
  const key = decodeURIComponent(record.s3.object.key.replace(/\+/g, ' '));
  const parsed = parseOriginalKey(key);
  if (!parsed) {
    console.log(`Skipping unexpected key ${key}`);
    return;
  }
  const ref = (await photosOf(parsed.userId)).doc(parsed.photoId);

  try {
    const original = await s3.send(new GetObjectCommand({ Bucket: bucket, Key: key }));
    const image = sharp(Buffer.from(await original.Body.transformToByteArray())).rotate(); // EXIF orientation
    const { width, height } = await image.metadata();
    const thumbnail = await image.resize(320, 320, { fit: 'inside' }).webp({ quality: 80 }).toBuffer();

    await s3.send(
      new PutObjectCommand({
        Bucket: bucket,
        Key: thumbnailKey(parsed.userId, parsed.photoId),
        Body: thumbnail,
        ContentType: 'image/webp',
      }),
    );
    await updatePhoto(ref, { status: 'ready', width, height, processedAt: new Date().toISOString() });
    console.log(`Thumbnail created for ${key} (${width}x${height})`);
  } catch (err) {
    console.error(`Processing ${key} failed`, err);
    await updatePhoto(ref, { status: 'failed' });
  }
}

export async function handler(event) {
  await Promise.all(event.Records.map(processRecord));
}
