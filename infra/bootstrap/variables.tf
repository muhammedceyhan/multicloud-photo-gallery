variable "project" {
  type    = string
  default = "photogallery"
}

variable "aws_region" {
  type    = string
  default = "eu-north-1"
}

variable "gcp_project_id" {
  type        = string
  description = "Globally unique id of the Google Cloud / Firebase project to create, e.g. cloud-gallery-1234."
}

variable "gcp_region" {
  type    = string
  default = "europe-west1"
}

variable "entra_tenant_id" {
  type        = string
  description = "Microsoft Entra tenant (workforce or External ID) that holds the app registrations."
}

variable "github_owner" {
  type        = string
  description = "GitHub user or organisation that owns the repository."
}

variable "github_repo" {
  type    = string
  default = "multicloud-photo-gallery"
}

variable "github_subject_prefix" {
  type        = string
  description = "sub_claim_prefix from GET /repos/{owner}/{repo}/actions/oidc/customization/sub; empty = classic repo:<owner>/<repo>."
  default     = ""
}

variable "budget_email" {
  type        = string
  description = "Address that receives the AWS budget alerts."
}

variable "budget_amount_usd" {
  type    = number
  default = 5
}
