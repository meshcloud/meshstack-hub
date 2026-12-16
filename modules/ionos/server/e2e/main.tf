variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.fixtures.ionos.mesh_tenant_id)
    error_message = "test_context must provide fixtures.ionos.mesh_tenant_id, the tenant (an IONOS Cloud datacenter) to order the building block for."
  }

  validation {
    # `try` because `test_context` is untyped, so a hub run need not set `mode` at all.
    condition     = contains(["hub", "foundation"], try(var.test_context.mode, "hub"))
    error_message = "test_context.mode must be \"hub\" (the default) or \"foundation\"."
  }
}

# Only hub mode reads them: it builds the definition, which stores them. In foundation mode the
# published definition already holds its own.
variable "ionos_username" {
  type        = string
  default     = null
  description = "IONOS Cloud user with edit access to the fixture datacenter, with two-factor authentication off."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  default     = null
  description = "Password of `ionos_username`."
}

locals {
  # `try` because `test_context` is untyped, so a hub run need not set `mode` at all.
  mode = try(var.test_context.mode, "hub")
}

module "definition" {
  source = "./modes/${local.mode}"

  test_context = var.test_context
  ionos = {
    username = var.ionos_username
    password = var.ionos_password
  }
}

resource "meshstack_building_block" "this" {
  # Also orders teardown: the delete run must finish before the definition is destroyed.
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name = "${var.test_context.run_id}-server"
    # `datacenter_id` is a PLATFORM_TENANT_ID input, which meshStack resolves from this tenant.
    target_ref = {
      kind = "meshTenant"
      uuid = var.test_context.fixtures.ionos.mesh_tenant_id
    }

    inputs = {
      # Names the server, its LAN, NIC and boot volume in the fixture datacenter.
      name = { value = jsonencode("${var.test_context.run_id}-vm") }
      # A non-empty cloud-init exercises the optional user_data path through the create.
      cloud_init = { value = jsonencode("#cloud-config\nwrite_files:\n  - path: /etc/e2e-marker\n    content: ok\n") }
    }
  }
}
