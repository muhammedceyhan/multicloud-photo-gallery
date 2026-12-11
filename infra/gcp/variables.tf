variable "gcp_project_id" {
  type = string
}

variable "gcp_region" {
  type    = string
  default = "europe-west1"
}

variable "firestore_location" {
  type        = string
  description = "Multi-region eur3 (Belgium + Netherlands). The free quota applies to the (default) database."
  default     = "eur3"
}
