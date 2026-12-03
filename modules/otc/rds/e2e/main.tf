variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.fixtures.otc.mesh_tenant_id)
    error_message = "test_context must provide fixtures.otc.mesh_tenant_id, the tenant to order the building blocks for."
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

locals {
  tenant = {
    kind = "meshTenant"
    uuid = var.test_context.fixtures.otc.mesh_tenant_id
  }
}

# The database takes its VPC and subnet from a parent network building block.
resource "meshstack_building_block" "network" {
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.network_version_ref

    display_name = "${var.test_context.run_id}-db-net"
    target_ref   = local.tenant

    inputs = {
      name = { value = jsonencode("${var.test_context.run_id}-db") }
      # The database is reached from inside the VPC only, so it needs no way out.
      snat_enabled = { value = jsonencode(false) }
    }
  }
}

resource "meshstack_building_block" "this" {
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name               = "${var.test_context.run_id}-db"
    target_ref                 = local.tenant
    parent_building_block_refs = [meshstack_building_block.network.ref]

    inputs = {
      name    = { value = jsonencode("${var.test_context.run_id}-db") }
      db_type = { value = jsonencode("PostgreSQL") }
      # The smallest the definition allows, to keep a nightly instance cheap.
      size         = { value = jsonencode("small") }
      storage_size = { value = jsonencode(40) }
    }
  }
}
