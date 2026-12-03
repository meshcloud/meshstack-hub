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

  validation {
    # meshstack-smoke-test has no T Cloud Public platform to build a definition against yet, so only
    # a foundation that has deployed one can run this test.
    condition     = try(var.test_context.mode, "hub") == "foundation"
    error_message = "test_context.mode must be \"foundation\": this module has no hub mode yet."
  }
}

module "definition" {
  source = "./modes/foundation"

  test_context = var.test_context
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
