# Two app registrations in Microsoft Entra ID:
#   api - the resource the SPA requests tokens for (scope Photos.ReadWrite);
#         API Gateway validates these tokens.
#   spa - the React front end (MSAL, authorization code + PKCE).

data "azuread_client_config" "current" {}

resource "random_uuid" "scope_id" {}

resource "azuread_application" "api" {
  display_name     = "${var.project}-api"
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]

  api {
    requested_access_token_version = 2

    oauth2_permission_scope {
      id                         = random_uuid.scope_id.result
      value                      = "Photos.ReadWrite"
      type                       = "User"
      enabled                    = true
      admin_consent_display_name = "Read and write own photos"
      admin_consent_description  = "Allows the app to read and upload the signed-in user's photos."
      user_consent_display_name  = "Read and write your photos"
      user_consent_description   = "Allows the app to read and upload your photos."
    }
  }

  # Managed by azuread_application_identifier_uri.api below.
  lifecycle {
    ignore_changes = [identifier_uris]
  }
}

resource "azuread_application_identifier_uri" "api" {
  application_id = azuread_application.api.id
  identifier_uri = "api://${azuread_application.api.client_id}"
}

resource "azuread_service_principal" "api" {
  client_id = azuread_application.api.client_id
  owners    = [data.azuread_client_config.current.object_id]
}

resource "azuread_application" "spa" {
  display_name     = "${var.project}-spa"
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]

  single_page_application {
    redirect_uris = [for o in local.web_origins : "${o}/"]
  }

  required_resource_access {
    resource_app_id = azuread_application.api.client_id
    resource_access {
      id   = random_uuid.scope_id.result
      type = "Scope"
    }
  }
}

resource "azuread_service_principal" "spa" {
  client_id = azuread_application.spa.client_id
  owners    = [data.azuread_client_config.current.object_id]
}

# Users are not asked to consent to our own API scope.
resource "azuread_application_pre_authorized" "spa" {
  application_id       = azuread_application.api.id
  authorized_client_id = azuread_application.spa.client_id
  permission_ids       = [random_uuid.scope_id.result]
}
