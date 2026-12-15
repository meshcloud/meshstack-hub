locals {
  # The provider reads a ref without a uuid as unknown, not as the shared runner.
  runner_ref = var.runner_ref.uuid == null ? null : var.runner_ref

  # The meshPanel Tags form sends each tag map as a list of {key, values} entries.
  tags = {
    landingzone    = { for e in var.tags.landingzone : e.key => e.values }
    building_block = { for e in var.tags.building_block : e.key => e.values }
  }
}

# Fails this run, rather than every datacenter building block's, when the administrator cannot sign
# in or is no administrator: listing users needs both.
data "http" "credentials_check" {
  url = "https://api.ionos.com/cloudapi/v6/um/users?depth=0&limit=1"

  request_headers = {
    Authorization = "Basic ${base64encode("${var.ionos_username}:${var.ionos_password}")}"
  }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "IONOS Cloud answered HTTP ${self.status_code} when listing users as ${var.ionos_username}. Check the password, that the user is a contract administrator, and that two-factor authentication is off for it."
    }
  }
}

resource "meshstack_location" "this" {
  lifecycle {
    enabled = !var.use_global_location
  }

  metadata = {
    name               = var.platform_identifier
    owned_by_workspace = var.workspace
  }

  spec = {
    display_name = var.platform_identifier
    description  = "IONOS Cloud location created by the IONOS Cloud Landing Zone."
  }
}

module "datacenter_integration" {
  source = "github.com/meshcloud/meshstack-hub//modules/ionos/datacenter?ref=${var.hub.git_ref}"

  ionos_username               = var.ionos_username
  ionos_password               = var.ionos_password
  ionos_location               = var.ionos_location
  ionos_datacenter_name_prefix = var.datacenter_name_prefix
  ionos_user_force_sec_auth    = var.ionos_user_force_sec_auth

  # A platform type of its own, named after the platform: its name is unique across the meshStack
  # instance, so a shared `IONOS` would make a second landing zone in the same instance fail.
  ionos_platform_type              = upper("IONOS-${var.platform_identifier}")
  ionos_platform_type_display_name = "IONOS Cloud (${var.platform_identifier})"
  ionos_platform_type_create       = true

  hub = var.hub

  meshstack = {
    owning_workspace_identifier = var.workspace
    runner_ref                  = local.runner_ref
    location_name               = var.use_global_location ? "global" : meshstack_location.this.metadata.name
    platform_identifier         = var.platform_identifier
    tags = {
      landingzone    = local.tags.landingzone
      building_block = local.tags.building_block
    }
  }

  depends_on = [data.http.credentials_check]
}
