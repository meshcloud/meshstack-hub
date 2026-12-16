variable "test_context" {
  type = object({
    hub_git_ref = string
    workspace   = string
    run_id      = string

    fixtures = object({
      ionos = object({
        # The platform type the fixture tenant's platform is registered as, which the definition
        # has to support.
        platform_type = string
      })
    })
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

module "server" {
  source = "../../../"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    tags                        = {}
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} IONOS Cloud Server"

  ionos_username      = nonsensitive(var.ionos.username)
  ionos_password      = var.ionos.password
  ionos_platform_type = var.test_context.fixtures.ionos.platform_type
}

output "version_ref" {
  value = module.server.building_block_definition.version_ref
}
