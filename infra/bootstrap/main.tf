# Bootstrap stack: the trust root of the project.
# Applied once from a laptop by the account owner (scripts/bootstrap.sh), then
# its state is migrated into the S3 bucket it creates.
# It creates: the remote-state bucket, the GitHub Actions OIDC identities on
# AWS, Google Cloud and Entra ID, the Google Cloud / Firebase project and the
# AWS budget alert.

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws         = { source = "hashicorp/aws", version = "~> 6.0" }
    google      = { source = "hashicorp/google", version = "~> 7.0" }
    google-beta = { source = "hashicorp/google-beta", version = "~> 7.0" }
    azuread     = { source = "hashicorp/azuread", version = "~> 3.0" }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = { project = var.project, stack = "bootstrap" }
  }
}

provider "google" {
  region = var.gcp_region
}

provider "google-beta" {
  region = var.gcp_region
}

provider "azuread" {
  tenant_id = var.entra_tenant_id
}

data "aws_caller_identity" "current" {}

locals {
  github_repo_full = "${var.github_owner}/${var.github_repo}"
  # Subjects GitHub puts in its OIDC token: PR runs and pushes to main.
  github_subjects = {
    pr   = "repo:${local.github_repo_full}:pull_request"
    main = "repo:${local.github_repo_full}:ref:refs/heads/main"
  }
}
