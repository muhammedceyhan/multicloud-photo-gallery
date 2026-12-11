import { PublicClientApplication } from '@azure/msal-browser';

const env = import.meta.env;

export const apiBaseUrl = env.VITE_API_BASE_URL;
export const apiScopes = [env.VITE_API_SCOPE];
export const gaMeasurementId = env.VITE_GA_MEASUREMENT_ID;

// Workforce tenant: https://login.microsoftonline.com/<tenant-id>
// External ID tenant: https://<subdomain>.ciamlogin.com/<tenant-id>
const authority = env.VITE_ENTRA_AUTHORITY;

export const msal = new PublicClientApplication({
  auth: {
    clientId: env.VITE_SPA_CLIENT_ID,
    authority,
    knownAuthorities: authority ? [new URL(authority).host] : [],
    redirectUri: `${window.location.origin}/`,
  },
  cache: { cacheLocation: 'sessionStorage' },
});
