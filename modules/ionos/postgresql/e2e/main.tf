variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.fixtures.ionos.mesh_tenant_id)
    error_message = "test_context must provide fixtures.ionos.mesh_tenant_id, the datacenter tenant to order the building block for."
  }
}

# The runner exports them as TF_VAR_<name>. Hub mode builds the definition, which stores them; a
# foundation has deployed its own.
variable "ionos_username" {
  type    = string
  default = null
}

variable "ionos_password" {
  type      = string
  default   = null
  sensitive = true
}

locals {
  # `try` because `test_context` is untyped, so a hub run need not set `mode` at all.
  mode = try(var.test_context.mode, "hub")
}

module "definition" {
  source = "./modes/${local.mode}"

  test_context = var.test_context
  backplane_secrets = {
    ionos_username = var.ionos_username
    ionos_password = var.ionos_password
  }
}

# Creates a DBaaS cluster and a private LAN for it in the fixture datacenter, both named
# `<run_id>-pg`. The cluster took 6 minutes to create and 2.5 to delete in a local test.
resource "meshstack_building_block" "this" {
  # Also orders teardown: the delete run needs the definition, which holds the credentials.
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name = "${var.test_context.run_id} IONOS Cloud PostgreSQL"
    target_ref = {
      kind = "meshTenant"
      uuid = var.test_context.fixtures.ionos.mesh_tenant_id
    }

    # Every other input keeps its default, the smallest cluster IONOS creates. The test opens no
    # connection: nothing outside the datacenter's LAN reaches the cluster.
    inputs = {
      name = { value = jsonencode("${var.test_context.run_id}-pg") }
    }
  }
}
