output "project_id" {
  value = var.gcp_project_id
}

output "hosting_site_id" {
  value = google_firebase_hosting_site.web.site_id
}

output "web_url" {
  value = google_firebase_hosting_site.web.default_url
}

# Consumed by infra/aws (terraform_remote_state) and written to Secrets Manager.
output "backend_service_account_key" {
  value     = base64decode(google_service_account_key.backend.private_key)
  sensitive = true
}
