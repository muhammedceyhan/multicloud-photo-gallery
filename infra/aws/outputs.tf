output "api_base_url" {
  value = trimsuffix(aws_apigatewayv2_stage.default.invoke_url, "/")
}

output "entra_authority" {
  value = local.entra_authority
}

output "spa_client_id" {
  value = azuread_application.spa.client_id
}

output "api_scope" {
  value = "api://${azuread_application.api.client_id}/Photos.ReadWrite"
}

output "bucket_name" {
  value = aws_s3_bucket.uploads.bucket
}
