# Cloud Gallery: a multi-cloud photo gallery (AWS + Google Cloud)

Users sign in with Microsoft Entra ID, upload photos and browse their private gallery.
The web front end and the database run on **Google Cloud (Firebase)**; the API, file
storage and the event-driven thumbnail function run on **AWS**.

**Live app:** https://cloud-gallery-hupb7r.web.app  
**Demo video:** [Watch on Google Drive](https://drive.google.com/file/d/19LdIi7xkLmb9up3J7qR2dbdXXJjJR6BD/view?usp=sharing)

![Architecture diagram](docs/architecture.png)

## Architecture

```mermaid
flowchart LR
  user((User / browser))

  subgraph GCP[Google Cloud - Firebase Spark plan]
    hosting[Firebase Hosting<br/>React SPA + GA4]
    firestore[(Firestore<br/>native mode)]
  end

  subgraph AWS
    apigw[API Gateway HTTP API<br/>JWT authorizer]
    api[Lambda: api]
    s3[(S3 bucket<br/>private)]
    thumb[Lambda: thumbnail]
    sm[Secrets Manager]
  end

  entra[Microsoft Entra ID]
  ga[Google Analytics 4]

  user -->|HTTPS| hosting
  user -->|sign-in, auth code + PKCE| entra
  hosting -->|Bearer token| apigw
  hosting -.->|custom events| ga
  apigw -->|validate JWT via JWKS| entra
  apigw --> api
  api -->|pre-sign, delete| s3
  user -->|PUT / GET with pre-signed URL| s3
  s3 -->|ObjectCreated event| thumb
  api -->|read key| sm
  thumb -->|read key| sm
  api -->|read / write| firestore
  thumb -->|status = ready| firestore
```

### Request flow

1. The SPA (Firebase Hosting) signs the user in with MSAL and gets an access token for the `Photos.ReadWrite` scope of the API app registration.
2. **API Gateway's JWT authorizer validates the token**: signature against the tenant's JWKS, issuer, audience, expiry and the `Photos.ReadWrite` scope. Only then is the `api` Lambda invoked, and it uses the verified `oid` claim as the user id.
3. `POST /photos` writes a record to **Firestore** (`users/{oid}/photos/{id}`, status `uploading`) and returns a 5-minute **pre-signed S3 PUT URL**.
4. The browser uploads the file **directly to S3**, confirms with `POST /photos/{id}/uploaded` and sends the GA4 event `upload_photo`.
5. S3 `ObjectCreated` on `uploads/` **triggers the `thumbnail` Lambda** (event, not HTTP). It creates a 320 px WebP thumbnail and sets the Firestore record to `ready`.
6. `GET /photos` lists the user's photos with short-lived pre-signed GET URLs. The gallery polls while thumbnails are being processed.

### How the two clouds talk

| Direction | Mechanism |
|---|---|
| Google Cloud → AWS | The SPA served by Firebase Hosting calls the API Gateway endpoint (CORS restricted to the Hosting origin). |
| AWS → Google Cloud | Both Lambdas read and write Firestore with a dedicated GCP service account (`roles/datastore.user` only). Its key is created by Terraform and stored only in **AWS Secrets Manager**. Firestore security rules deny all direct client access. |
| Terraform | The AWS stack reads the Google Cloud stack's outputs (web URL, service-account key) through `terraform_remote_state`. |

## Which component runs where, and why

| Requirement | Service | Cloud | Why this choice |
|---|---|---|---|
| Web interface | Firebase Hosting | Google Cloud | Free global CDN with HTTPS on the Spark plan; no billing account needed. |
| Database | Firestore (native mode) | Google Cloud | Free daily quota (1 GiB, 50k reads, 20k writes); serverless; no billing account needed. |
| Backend API | API Gateway HTTP API + Lambda | AWS | Scales to zero; the JWT authorizer validates Entra ID tokens without custom code. |
| Object storage | S3, private bucket | AWS | Native event notifications to Lambda, pre-signed URLs, all public access blocked. |
| Event-driven function | Lambda on S3 `ObjectCreated` | AWS | The canonical upload trigger; within the free tier. |
| Secrets | AWS Secrets Manager | AWS | Holds the GCP service-account key; the Lambdas fetch it at cold start. |
| Authentication | Microsoft Entra ID (app registrations `api` + `spa`) | Microsoft | Required by the assignment. Needs no Azure subscription. |
| Analytics | Google Analytics 4 | Google | Custom events `upload_photo`, `delete_photo`, `login`. |
| IaC | Terraform, one stack per cloud, remote state | Both | `infra/gcp`, `infra/aws`, `infra/bootstrap`. State lives in S3 with native locking. |
| CI/CD | GitHub Actions + OIDC | GitHub | No cloud credentials stored in GitHub: AWS OIDC role, GCP Workload Identity Federation, Entra federated credential. |

Why the clouds are split this way: the Google Cloud project has **no billing account linked**, so only no-cost Firebase/Spark services can run there. Everything that needs compute or object storage runs on AWS, where the free tier covers this workload.

## Repository layout

```
app/frontend          React + Vite SPA (MSAL, GA4), firebase.json
app/backend           Node 22 Lambdas: src/api.mjs, src/thumbnail.mjs + unit tests
infra/bootstrap       trust root: state bucket, GCP project, CI identities on 3 providers, budget
infra/gcp             Google Cloud stack: Firestore, security rules, Hosting site, backend SA
infra/aws             AWS stack: API Gateway, Lambdas, S3, Secrets Manager, Entra app registrations
.github/workflows     pr.yml (checks + plan), deploy.yml (apply + deploy), destroy.yml
scripts/bootstrap.sh  one-time setup from a laptop
```

## Secrets inventory

| Item | Where it lives | Who reads it |
|---|---|---|
| GCP service-account key (Firestore access) | AWS Secrets Manager `photogallery/gcp-firestore-key` | `api` and `thumbnail` Lambdas, at runtime through IAM (`secretsmanager:GetSecretValue` on this ARN only) |
| AWS credentials of the Lambdas | none; IAM execution roles | Lambda runtime |
| Cloud credentials for CI | none; OIDC (AWS role, GCP Workload Identity Federation, Entra federated credential) | GitHub Actions |
| Entra client secret | none; the SPA is a public client (PKCE), the API only validates tokens | n/a |

The repository and the GitHub settings hold only **variables**: tenant, client and project ids, role ARN, bucket name and GA measurement id. These are identifiers, not secrets. The Lambda environment holds only the secret's ARN and the bucket name. Terraform state contains the service-account key, so the state bucket is private, encrypted and versioned.

## How to deploy

Prerequisites: an AWS account, a Google account, a Microsoft Entra tenant where you are Global Administrator (a workforce tenant or an External ID tenant), a GitHub repository, Terraform ≥ 1.10, AWS CLI v2, Google Cloud CLI, Azure CLI (used only to log in to Entra), GitHub CLI and Node 22.

1. **Log in** locally: `aws login`, `gcloud auth application-default login`, `az login --allow-no-subscriptions --tenant <tenant-id>`, `gh auth login`.
2. **Bootstrap** (once): copy `infra/bootstrap/terraform.tfvars.example` to `terraform.tfvars`, fill it in, then run `./scripts/bootstrap.sh`. This creates:
   - the AWS budget alert
   - the S3 state bucket
   - the Google Cloud/Firebase project
   - the GitHub OIDC identities on all three providers

   The script then moves its own state into S3 and writes the GitHub repository variables. For an External ID tenant, also run `gh variable set ENTRA_EXTERNAL_SUBDOMAIN --body <subdomain>`.
3. **GA4**: create a GA4 property and web stream, then run `gh variable set GA_MEASUREMENT_ID --body G-XXXXXXX`.
4. **Push to `main`**: `deploy.yml` applies `infra/gcp`, then `infra/aws` (which also ships the Lambda code), then builds the SPA and deploys it with `firebase deploy`.
5. **Changes** go through pull requests: `pr.yml` runs lint, unit tests and the front-end build. It also runs `terraform fmt/validate` and `terraform plan` for both clouds, and posts the plan as a PR comment.
6. **Tear down** after the demo: run the *Destroy* workflow and type `destroy`. Bootstrap can be removed last with `terraform destroy` in `infra/bootstrap`.

## Resources not created by the application pipelines

| Item | How it is created | Justification |
|---|---|---|
| `infra/bootstrap` resources | Terraform, applied from a laptop | Trust root: a pipeline cannot create the identities it logs in with, nor the bucket that stores its own state. Its state is migrated to S3 afterwards. |
| AWS account, Google account, Entra tenant, GitHub repository | by hand | Accounts are prerequisites. |
| GitHub repository variables | `gh variable set` in `scripts/bootstrap.sh` | Outputs of bootstrap; identifiers only. |
| GA4 property and web data stream | by hand in the GA console | There is no official Terraform provider for the GA4 Admin API. |
| Entra External ID user flow (only if an External ID tenant is used) | by hand in the Entra admin center | The azuread provider has no resource for user flows. |
| Google Cloud budget alert | not created | Budgets attach to a billing account. This project has none, so it cannot incur any charge. |

## Cost estimate

| Service | Free allowance used | Expected monthly cost |
|---|---|---|
| Firebase Hosting | Spark: 10 GB storage, 360 MB/day transfer | $0 |
| Firestore | Spark: 1 GiB, 50k reads / 20k writes / 20k deletes per day | $0 |
| Google Cloud project | no billing account linked, cannot be charged | $0 |
| API Gateway HTTP API | 1M calls/month free for 12 months, then $1 per million | $0 |
| Lambda (2 functions) | 1M requests + 400,000 GB-s per month | $0 |
| S3 (uploads + state) | a few MB | < $0.05 |
| Secrets Manager | 1 secret at $0.40/month, pro-rated | ≤ $0.40 |
| CloudWatch Logs | 5 GB free, 7-day retention | $0 |
| AWS Budgets | first 2 budgets free | $0 |
| Microsoft Entra ID | free tier / External ID first 50,000 MAU free | $0 |
| **Total** | | **< $0.50 / month** |

A USD 5 AWS budget (80 % actual, 100 % forecast) is created by the very first `terraform apply`.

**Actual cost screenshots:**

AWS: $0.09 month-to-date across both projects, fully covered by Free Tier credits; amount due $0.00.

![AWS billing](docs/aws_cost.png)

Firebase (Google Cloud): Spark plan, "No-cost"; Firestore and Hosting usage well under 1 % of the free quotas.

![Firebase usage and billing](docs/firebase_cost.png)

## What I would improve

- Replace the GCP service-account key with keyless **Workload Identity Federation** (GCP trusting the Lambdas' AWS roles), which would remove the last stored secret.
- Automatic rotation of the service-account key.
- A separate read-only identity for `terraform plan` on pull requests.
- Malware scanning of uploads before generating thumbnails.

## Contribution

| Member | Contribution |
|---|---|
| Muhammed İkbal Ceyhan | Everything: architecture, Terraform (both clouds), application code, CI/CD, documentation, demo |
