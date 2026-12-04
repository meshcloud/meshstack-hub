variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.fixtures.otc.mesh_tenant_id)
    error_message = "test_context must provide fixtures.otc.mesh_tenant_id, the tenant to order the building block for."
  }
}

# The runner exports them as TF_VAR_<name>. Hub mode builds the backplane with them; a foundation
# has deployed its own.
variable "otc_access_key" {
  type      = string
  default   = null
  sensitive = true
}

variable "otc_secret_key" {
  type      = string
  default   = null
  sensitive = true
}

locals {
  mode = try(var.test_context.mode, "hub")
}

module "definition" {
  source = "./modes/${local.mode}"

  test_context = var.test_context
  backplane_secrets = {
    otc_access_key = var.otc_access_key
    otc_secret_key = var.otc_secret_key
  }
}

resource "meshstack_building_block" "this" {
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name = "${var.test_context.run_id}-network"
    target_ref = {
      kind = "meshTenant"
      uuid = var.test_context.fixtures.otc.mesh_tenant_id
    }

    inputs = {
      name = { value = jsonencode(var.test_context.run_id) }
      # The NAT gateway is the slowest and most failure-prone part of the network, so the test keeps it.
      snat_enabled = { value = jsonencode(true) }
    }
  }
}
