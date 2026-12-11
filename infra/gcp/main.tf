terraform {
  required_version = ">= 1.10"
  required_providers {
    google      = { source = "hashicorp/google", version = "~> 7.0" }
    google-beta = { source = "hashicorp/google-beta", version = "~> 7.0" }
  }

  # Remote state in the S3 bucket created by infra/bootstrap (bucket and
  # region come from -backend-config). Google Cloud Storage would need a
  # billing account, which this project deliberately does not have.
  backend "s3" {
    key          = "gcp.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "google" {
  project = var.gcp_project_id
  region  = var.gcp_region
}

provider "google-beta" {
  project = var.gcp_project_id
  region  = var.gcp_region
}

resource "google_project_service" "app" {
  for_each = toset([
    "firestore.googleapis.com",
    "firebaserules.googleapis.com",
    "firebasehosting.googleapis.com",
  ])
  service            = each.value
  disable_on_destroy = false
}
