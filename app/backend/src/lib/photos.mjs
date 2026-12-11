// Pure helpers (no cloud SDKs) so they can be unit-tested.

export const MAX_UPLOAD_BYTES = 10 * 1024 * 1024;

const EXTENSIONS = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

/** Validates the body of POST /photos. Returns { value } or { error }. */
export function validateNewPhoto(body) {
  if (!body || typeof body !== 'object') return { error: 'JSON body required' };
  const { fileName, contentType, size } = body;
  const caption = typeof body.caption === 'string' ? body.caption.trim() : '';

  if (typeof fileName !== 'string' || fileName.length === 0 || fileName.length > 200) {
    return { error: 'fileName must be 1-200 characters' };
  }
  if (!EXTENSIONS[contentType]) {
    return { error: 'Only JPEG, PNG and WebP images are allowed' };
  }
  if (!Number.isInteger(size) || size <= 0 || size > MAX_UPLOAD_BYTES) {
    return { error: `size must be between 1 byte and ${MAX_UPLOAD_BYTES} bytes` };
  }
  if (caption.length > 300) return { error: 'caption must be at most 300 characters' };

  return { value: { fileName, contentType, size, caption } };
}

export function originalKey(userId, photoId, contentType) {
  return `uploads/${userId}/${photoId}.${EXTENSIONS[contentType]}`;
}

export function thumbnailKey(userId, photoId) {
  return `thumbnails/${userId}/${photoId}.webp`;
}

/** "uploads/<userId>/<photoId>.<ext>" -> { userId, photoId } or null. */
export function parseOriginalKey(key) {
  const m = /^uploads\/([A-Za-z0-9_-]+)\/([0-9a-f-]{36})\.(jpg|png|webp)$/.exec(key ?? '');
  return m ? { userId: m[1], photoId: m[2] } : null;
}

/** Stable user id from verified Entra ID claims (object id of the user). */
export function userIdFromClaims(claims) {
  return claims?.oid ?? claims?.sub ?? null;
}
