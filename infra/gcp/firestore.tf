# Firestore (native mode) on the Spark free quota: 1 GiB storage,
# 50k reads / 20k writes / 20k deletes per day.
# Data model: users/{userId}/photos/{photoId}
resource "google_firestore_database" "main" {
  name                    = "(default)"
  location_id             = var.firestore_location
  type                    = "FIRESTORE_NATIVE"
  delete_protection_state = "DELETE_PROTECTION_DISABLED"
  deletion_policy         = "DELETE"
  depends_on              = [google_project_service.app]
}

# Browsers never talk to Firestore directly; only the backend service
# account (IAM) can. Security rules therefore deny all client access.
resource "google_firebaserules_ruleset" "firestore" {
  source {
    files {
      name    = "firestore.rules"
      content = <<-EOT
        rules_version = '2';
        service cloud.firestore {
          match /databases/{database}/documents {
            match /{document=**} {
              allow read, write: if false;
            }
          }
        }
      EOT
    }
  }
  depends_on = [google_firestore_database.main]
}

resource "google_firebaserules_release" "firestore" {
  name         = "cloud.firestore"
  ruleset_name = google_firebaserules_ruleset.firestore.name
  lifecycle {
    replace_triggered_by = [google_firebaserules_ruleset.firestore]
  }
}

# Identity the AWS Lambdas use to reach Firestore. Its key is the one real
# secret of the system: it is stored only in AWS Secrets Manager.
resource "google_service_account" "backend" {
  account_id   = "aws-backend"
  display_name = "AWS Lambda backend (Firestore access)"
}

resource "google_project_iam_member" "backend_firestore" {
  project = var.gcp_project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.backend.email}"
}

resource "google_service_account_key" "backend" {
  service_account_id = google_service_account.backend.name
}
