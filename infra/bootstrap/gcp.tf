# Google Cloud project on the no-cost Firebase Spark plan: no billing account
# is linked, so this project cannot generate charges at all.

resource "google_project" "main" {
  name            = "Cloud Gallery"
  project_id      = var.gcp_project_id
  deletion_policy = "DELETE"
  labels          = { project = var.project }
}

resource "google_project_service" "bootstrap" {
  for_each = toset([
    "cloudresourcemanager.googleapis.com",
    "serviceusage.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
    "firebase.googleapis.com",
  ])
  project            = google_project.main.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_firebase_project" "main" {
  provider   = google-beta
  project    = google_project.main.project_id
  depends_on = [google_project_service.bootstrap]
}

# ---------- GitHub Actions identity (Workload Identity Federation, no key) ----------
resource "google_service_account" "github" {
  project      = google_project.main.project_id
  account_id   = "github-actions"
  display_name = "GitHub Actions (Terraform + Firebase deploy)"
  depends_on   = [google_project_service.bootstrap]
}

resource "google_project_iam_member" "github" {
  for_each = toset([
    "roles/editor",                          # create Firestore, service accounts, keys
    "roles/firebase.admin",                  # Hosting sites, deploys, security rules
    "roles/resourcemanager.projectIamAdmin", # grant the backend SA access to Firestore
    "roles/serviceusage.serviceUsageAdmin",  # enable the APIs the app stack needs
  ])
  project = google_project.main.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.github.email}"
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = google_project.main.project_id
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"
  depends_on                = [google_project_service.bootstrap]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = google_project.main.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc"
  display_name                       = "GitHub OIDC"
  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
  }
  attribute_condition = "assertion.repository == \"${local.github_repo_full}\""
  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account_iam_member" "github_wif" {
  service_account_id = google_service_account.github.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${local.github_repo_full}"
}
