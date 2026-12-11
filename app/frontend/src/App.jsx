import { useCallback, useEffect, useState } from 'react';
import { AuthenticatedTemplate, UnauthenticatedTemplate, useMsal } from '@azure/msal-react';
import { apiScopes } from './config.js';
import { listPhotos, uploadPhoto, deletePhoto } from './api.js';
import { trackEvent } from './analytics.js';

export default function App() {
  const { instance, accounts } = useMsal();
  const account = accounts[0];

  return (
    <div className="page">
      <header>
        <h1>Cloud Gallery</h1>
        <AuthenticatedTemplate>
          <span className="user">{account?.name ?? account?.username}</span>
          <button className="secondary" onClick={() => instance.logoutRedirect()}>
            Sign out
          </button>
        </AuthenticatedTemplate>
      </header>

      <UnauthenticatedTemplate>
        <section className="welcome">
          <p>Your private photo gallery. Sign in with your Microsoft Entra ID account to continue.</p>
          <button onClick={() => instance.loginRedirect({ scopes: apiScopes })}>Sign in with Microsoft</button>
        </section>
      </UnauthenticatedTemplate>

      <AuthenticatedTemplate>
        <Gallery />
      </AuthenticatedTemplate>
    </div>
  );
}

function Gallery() {
  const [photos, setPhotos] = useState([]);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  const refresh = useCallback(async () => {
    try {
      setPhotos(await listPhotos());
      setError('');
    } catch (err) {
      setError(err.message);
    }
  }, []);

  useEffect(() => {
    refresh();
  }, [refresh]);

  // While the AWS Lambda is still building thumbnails, poll every 3 s.
  const pending = photos.some((p) => p.status === 'processing');
  useEffect(() => {
    if (!pending) return undefined;
    const t = setInterval(refresh, 3000);
    return () => clearInterval(t);
  }, [pending, refresh]);

  async function onUpload(e) {
    e.preventDefault();
    const form = e.currentTarget;
    const file = form.file.files[0];
    if (!file) return;
    setBusy(true);
    try {
      await uploadPhoto(file, form.caption.value);
      trackEvent('upload_photo', { file_type: file.type, file_size_kb: Math.round(file.size / 1024) });
      form.reset();
      await refresh();
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  async function onDelete(photo) {
    if (!window.confirm(`Delete "${photo.caption || photo.fileName}"?`)) return;
    try {
      await deletePhoto(photo.id);
      trackEvent('delete_photo');
      await refresh();
    } catch (err) {
      setError(err.message);
    }
  }

  return (
    <main>
      <form className="upload" onSubmit={onUpload}>
        <input name="file" type="file" accept="image/jpeg,image/png,image/webp" required />
        <input name="caption" type="text" placeholder="Caption (optional)" maxLength={300} />
        <button disabled={busy}>{busy ? 'Uploading…' : 'Upload'}</button>
      </form>

      {error && <p className="error">{error}</p>}
      {photos.length === 0 && !error && <p className="muted">No photos yet. Upload your first one.</p>}

      <ul className="grid">
        {photos.map((p) => (
          <li key={p.id} className="card">
            {p.status === 'ready' ? (
              <a href={p.url} target="_blank" rel="noreferrer">
                <img src={p.thumbnailUrl} alt={p.caption || p.fileName} loading="lazy" />
              </a>
            ) : (
              <div className="placeholder">{p.status === 'failed' ? 'Processing failed' : 'Processing…'}</div>
            )}
            <div className="meta">
              <span title={p.fileName}>{p.caption || p.fileName}</span>
              <button className="link" onClick={() => onDelete(p)} aria-label="Delete photo">
                Delete
              </button>
            </div>
            <small className="muted">
              {new Date(p.createdAt).toLocaleString()}
              {p.width ? ` · ${p.width}×${p.height}` : ''}
            </small>
          </li>
        ))}
      </ul>
    </main>
  );
}
