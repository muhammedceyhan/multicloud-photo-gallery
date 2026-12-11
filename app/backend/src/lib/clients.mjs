// Cloud SDK clients shared by both Lambdas.
import { S3Client } from '@aws-sdk/client-s3';
import { SecretsManagerClient, GetSecretValueCommand } from '@aws-sdk/client-secrets-manager';
import { Firestore } from '@google-cloud/firestore';

export const s3 = new S3Client({});
export const bucket = process.env.S3_BUCKET;

let dbPromise; // reused across warm invocations

/**
 * Firestore client on Google Cloud. The service-account key is read from
 * AWS Secrets Manager at cold start; it never appears in code or settings.
 */
export function db() {
  dbPromise ??= new SecretsManagerClient({})
    .send(new GetSecretValueCommand({ SecretId: process.env.GCP_KEY_SECRET_ID }))
    .then(({ SecretString }) => {
      const key = JSON.parse(SecretString);
      return new Firestore({
        projectId: key.project_id,
        credentials: { client_email: key.client_email, private_key: key.private_key },
        preferRest: true, // faster cold starts than gRPC
      });
    })
    .catch((err) => {
      dbPromise = undefined; // retry on the next invocation
      throw err;
    });
  return dbPromise;
}

/** Firestore reference users/{userId}/photos[/{photoId}]. */
export async function photosOf(userId) {
  return (await db()).collection('users').doc(userId).collection('photos');
}
