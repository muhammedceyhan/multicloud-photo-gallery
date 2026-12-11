terraform {
  required_version = ">= 1.10"
  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 6.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.6" }
    azuread = { source = "hashicorp/azuread", version = "~> 3.0" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
  }

  # Remote state in S3 with native lock file (created by infra/bootstrap).
  # bucket / region come from -backend-config.
  backend "s3" {
    key          = "aws.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = { project = var.project, stack = "aws" }
  }
}

# Microsoft Entra ID app registrations of the API and the SPA.
provider "azuread" {
  tenant_id = var.entra_tenant_id
}

data "aws_caller_identity" "current" {}

# Outputs of the Google Cloud stack: web URL, project, backend service account key.
data "terraform_remote_state" "gcp" {
  backend = "s3"
  config = {
    bucket = var.tfstate_bucket
    key    = "gcp.tfstate"
    region = var.aws_region
  }
}

locals {
  gcp         = data.terraform_remote_state.gcp.outputs
  bucket_name = "${var.project}-uploads-${data.aws_caller_identity.current.account_id}"

  # Workforce tenant: login.microsoftonline.com. External ID tenant: <subdomain>.ciamlogin.com.
  external_tenant = var.entra_external_subdomain != ""
  entra_authority = local.external_tenant ? "https://${var.entra_external_subdomain}.ciamlogin.com/${var.entra_tenant_id}" : "https://login.microsoftonline.com/${var.entra_tenant_id}"
  entra_issuer    = local.external_tenant ? "https://${var.entra_tenant_id}.ciamlogin.com/${var.entra_tenant_id}/v2.0" : "https://login.microsoftonline.com/${var.entra_tenant_id}/v2.0"

  web_origins = concat([local.gcp.web_url], var.extra_web_origins)
}
