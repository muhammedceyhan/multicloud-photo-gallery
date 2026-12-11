// Google Analytics 4 (gtag.js). The measurement ID is public, not a secret.
import { gaMeasurementId } from './config.js';

window.dataLayer = window.dataLayer || [];
function gtag() {
  window.dataLayer.push(arguments); // gtag expects the arguments object
}

if (gaMeasurementId) {
  const script = document.createElement('script');
  script.async = true;
  script.src = `https://www.googletagmanager.com/gtag/js?id=${gaMeasurementId}`;
  document.head.appendChild(script);
  gtag('js', new Date());
  gtag('config', gaMeasurementId);
}

/** Sends a GA4 event, e.g. trackEvent('upload_photo', { file_type: 'image/jpeg' }). */
export function trackEvent(name, params = {}) {
  if (gaMeasurementId) gtag('event', name, params);
}
