# These values are identifiers, not secrets. scripts/bootstrap.sh stores them
# as GitHub repository *variables*.
output "github_variables" {
  value = {
    AWS_ROLE_ARN        = aws_iam_role.github.arn
    AWS_REGION          = var.aws_region
    TFSTATE_BUCKET      = aws_s3_bucket.tfstate.bucket
    GCP_PROJECT_ID      = google_project.main.project_id
    GCP_WIF_PROVIDER    = google_iam_workload_identity_pool_provider.github.name
    GCP_SERVICE_ACCOUNT = google_service_account.github.email
    ENTRA_TENANT_ID     = var.entra_tenant_id
    ENTRA_CLIENT_ID     = azuread_application.github.client_id
  }
}
