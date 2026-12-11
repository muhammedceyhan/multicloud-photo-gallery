import { InteractionRequiredAuthError } from '@azure/msal-browser';
import { msal, apiBaseUrl, apiScopes } from './config.js';

async function getToken() {
  const account = msal.getActiveAccount() ?? msal.getAllAccounts()[0];
  try {
    const result = await msal.acquireTokenSilent({ scopes: apiScopes, account });
    return result.accessToken;
  } catch (err) {
    if (err instanceof InteractionRequiredAuthError) {
      await msal.acquireTokenRedirect({ scopes: apiScopes, account });
    }
    throw err;
  }
}

async function call(path, options = {}) {
  const res = await fetch(`${apiBaseUrl}${path}`, {
    ...options,
    headers: {
      ...options.headers,
      Authorization: `Bearer ${await getToken()}`,
      'Content-Type': 'application/json',
    },
  });
  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    throw new Error(body.error ?? `Request failed (${res.status})`);
  }
  return res.status === 204 ? null : res.json();
}

export const listPhotos = () => call('/photos');

export const deletePhoto = (id) => call(`/photos/${id}`, { method: 'DELETE' });

/** 1) create the record, 2) PUT the file straight to S3, 3) confirm. */
export async function uploadPhoto(file, caption) {
  const { photo, uploadUrl } = await call('/photos', {
    method: 'POST',
    body: JSON.stringify({ fileName: file.name, contentType: file.type, size: file.size, caption }),
  });

  const put = await fetch(uploadUrl, {
    method: 'PUT',
    headers: { 'Content-Type': file.type },
    body: file,
  });
  if (!put.ok) throw new Error(`Upload to storage failed (${put.status})`);

  await call(`/photos/${photo.id}/uploaded`, { method: 'POST' });
  return photo;
}
