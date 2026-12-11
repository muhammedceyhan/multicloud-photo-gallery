variable "project" {
  type    = string
  default = "photogallery"
}

variable "aws_region" {
  type    = string
  default = "eu-north-1"
}

variable "tfstate_bucket" {
  type        = string
  description = "State bucket created by infra/bootstrap (also holds the gcp stack state)."
}

variable "entra_tenant_id" {
  type = string
}

variable "entra_external_subdomain" {
  type        = string
  description = "Set for an Entra External ID tenant (the <subdomain> of <subdomain>.ciamlogin.com); empty for a workforce tenant."
  default     = ""
}

variable "extra_web_origins" {
  type        = list(string)
  description = "Extra origins allowed by CORS and as SPA redirect URIs, e.g. the local dev server."
  default     = ["http://localhost:5173"]
}
