variable "test_context" {
  type = object({
    hub_git_ref = string
    workspace   = string
    run_id      = string
  })
  nullable = false
}

variable "ionos" {
  type = object({
    username = string
    password = string
  })
  sensitive = true
  nullable  = false

  validation {
    condition     = var.ionos.username != null && var.ionos.password != null
    error_message = "Hub mode builds the definition, which needs TF_VAR_ionos_username and TF_VAR_ionos_password."
  }
}

locals {
  # A platform identifier can never be reused in meshStack, not even after the platform is deleted,
  # so it must be unique per run.
  platform_identifier = "${var.test_context.run_id}-ion"

  # The datacenters of every meshStack instance share one IONOS Cloud contract, so the prefix is what
  # marks a leftover as a smoke test's.
  datacenter_name_prefix = "smoke"
}

module "datacenter" {
  source = "../../../"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    platform_identifier         = local.platform_identifier
    tags = {
      # The smoke-test workspace makes these tags mandatory, and a landing zone has to offer every
      # value a project assigned to it may carry.
      landingzone = {
        confidentiality = ["Public", "Internal", "Confidential"]
        environment     = ["dev", "qa", "prod"]
      }
      building_block = {}
    }
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} IONOS Cloud Datacenter"

  ionos_username               = nonsensitive(var.ionos.username)
  ionos_password               = var.ionos.password
  ionos_datacenter_name_prefix = local.datacenter_name_prefix

  # A type of its own: its name and display name are unique across the instance.
  ionos_platform_type              = upper("${var.test_context.run_id}-ionos")
  ionos_platform_type_display_name = "${var.test_context.run_id} IONOS Cloud"
  ionos_platform_type_create       = true
}

output "platform_ref" {
  value = module.datacenter.platform_ref
}

output "landingzone_ref" {
  value = module.datacenter.landingzone_ref
}

output "datacenter_name_prefix" {
  value = local.datacenter_name_prefix
}
