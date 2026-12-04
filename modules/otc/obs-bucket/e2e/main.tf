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

    display_name = "${var.test_context.run_id}-obs"
    target_ref = {
      kind = "meshTenant"
      uuid = var.test_context.fixtures.otc.mesh_tenant_id
    }

    inputs = {
      # A chosen name, not a generated one: it is known at plan time, which is the path that once
      # looked the bucket's KMS key up before it existed.
      bucket_name = { value = jsonencode("${var.test_context.run_id}-obs") }
      # The test writes no object, but a bucket kept by the delete run would leak, so nothing may keep it.
      force_destroy = { value = jsonencode(true) }
    }
  }
}
