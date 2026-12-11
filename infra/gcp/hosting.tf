# Front end: Firebase Hosting (Spark plan, free). Content is deployed by
# GitHub Actions with `firebase deploy` using Workload Identity Federation.
resource "google_firebase_hosting_site" "web" {
  provider   = google-beta
  site_id    = var.gcp_project_id
  depends_on = [google_project_service.app]
}
