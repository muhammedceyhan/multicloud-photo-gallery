import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  validateNewPhoto,
  originalKey,
  thumbnailKey,
  parseOriginalKey,
  userIdFromClaims,
  MAX_UPLOAD_BYTES,
} from '../src/lib/photos.mjs';

const ok = { fileName: 'cat.jpg', contentType: 'image/jpeg', size: 1234, caption: ' my cat ' };
const id = '3f2b8c1e-0d4a-4b7a-9c3e-1a2b3c4d5e6f';

test('accepts a valid photo and trims the caption', () => {
  assert.deepEqual(validateNewPhoto(ok).value, { ...ok, caption: 'my cat' });
});

test('rejects bad content type, size and missing body', () => {
  assert.ok(validateNewPhoto({ ...ok, contentType: 'application/pdf' }).error);
  assert.ok(validateNewPhoto({ ...ok, size: MAX_UPLOAD_BYTES + 1 }).error);
  assert.ok(validateNewPhoto({ ...ok, size: 0 }).error);
  assert.ok(validateNewPhoto({ ...ok, caption: 'x'.repeat(301) }).error);
  assert.ok(validateNewPhoto(null).error);
});

test('object keys round-trip', () => {
  const key = originalKey('user-1', id, 'image/png');
  assert.equal(key, `uploads/user-1/${id}.png`);
  assert.deepEqual(parseOriginalKey(key), { userId: 'user-1', photoId: id });
  assert.equal(thumbnailKey('user-1', id), `thumbnails/user-1/${id}.webp`);
});

test('ignores keys outside uploads/ and path tricks', () => {
  assert.equal(parseOriginalKey(`thumbnails/u1/${id}.webp`), null);
  assert.equal(parseOriginalKey('uploads/u1/notes.txt'), null);
  assert.equal(parseOriginalKey(`uploads/../${id}.jpg`), null);
});

test('user id comes from the oid claim', () => {
  assert.equal(userIdFromClaims({ oid: 'abc', sub: 'xyz' }), 'abc');
  assert.equal(userIdFromClaims({ sub: 'xyz' }), 'xyz');
  assert.equal(userIdFromClaims(undefined), null);
});
