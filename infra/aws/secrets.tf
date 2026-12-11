# The Google Cloud service-account key that lets the Lambdas use Firestore.
# Created by infra/gcp, stored only here; the Lambdas read it at cold start.
resource "aws_secretsmanager_secret" "gcp_key" {
  name                    = "${var.project}/gcp-firestore-key"
  description             = "Google Cloud service account key for Firestore access"
  recovery_window_in_days = 0 # allows destroy/recreate during the course
}

resource "aws_secretsmanager_secret_version" "gcp_key" {
  secret_id     = aws_secretsmanager_secret.gcp_key.id
  secret_string = local.gcp.backend_service_account_key
}
