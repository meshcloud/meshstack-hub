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

locals {
  tenant = {
    kind = "meshTenant"
    uuid = var.test_context.fixtures.otc.mesh_tenant_id
  }
}

# The cluster takes its VPC and subnet from a parent network building block.
resource "meshstack_building_block" "network" {
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.network_version_ref

    display_name = "${var.test_context.run_id}-cce-net"
    target_ref   = local.tenant

    inputs = {
      name = { value = jsonencode("${var.test_context.run_id}-cce") }
      # Nodes pull public images through the NAT gateway, as a cluster in real use does.
      snat_enabled = { value = jsonencode(true) }
    }
  }
}

resource "meshstack_building_block" "this" {
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name               = "${var.test_context.run_id}-cce"
    target_ref                 = local.tenant
    parent_building_block_refs = [meshstack_building_block.network.ref]

    inputs = {
      name = { value = jsonencode("${var.test_context.run_id}-cce") }
      # One node in the default zone is enough to show the node pool comes up, and keeps a nightly
      # cluster cheap.
      node_count = { value = jsonencode(1) }
      public_api = { value = jsonencode(true) }
    }
  }
}

# The kubeconfig carries the cluster's admin key, and a failed assertion prints every value it reads
# into the test log. So the check runs here and only its verdict reaches the test.
output "kubeconfig_has_cluster" {
  # `try` because a failed run reports no kubeconfig, which is the assertion's to report.
  value = try(yamldecode(jsondecode(meshstack_building_block.this.status.outputs["kubeconfig"].value)).clusters[0].cluster.server != "", false)
}
