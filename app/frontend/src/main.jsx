import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { MsalProvider } from '@azure/msal-react';
import { EventType } from '@azure/msal-browser';
import { msal } from './config.js';
import { trackEvent } from './analytics.js';
import App from './App.jsx';
import './styles.css';

msal.addEventCallback((event) => {
  if (event.eventType === EventType.LOGIN_SUCCESS && event.payload?.account) {
    msal.setActiveAccount(event.payload.account);
    trackEvent('login', { method: 'entra_id' });
  }
});

await msal.initialize();
await msal.handleRedirectPromise();

createRoot(document.getElementById('root')).render(
  <StrictMode>
    <MsalProvider instance={msal}>
      <App />
    </MsalProvider>
  </StrictMode>,
);
