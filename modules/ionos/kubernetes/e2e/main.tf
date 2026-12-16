variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.fixtures.ionos.mesh_tenant_id)
    error_message = "test_context must provide fixtures.ionos.mesh_tenant_id, the tenant to order the building block for."
  }
}

# The runner exports them as TF_VAR_<name>. Hub mode builds the definition, which stores them; a
# foundation's published definition holds its own.
variable "ionos_username" {
  type        = string
  default     = null
  description = "Administrator of the IONOS Cloud contract the test creates the cluster in, with two-factor authentication off."
}

variable "ionos_password" {
  type        = string
  default     = null
  sensitive   = true
  description = "Password of `ionos_username`."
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

resource "meshstack_building_block" "this" {
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name = "${var.test_context.run_id}-k8s"
    target_ref = {
      kind = "meshTenant"
      uuid = var.test_context.fixtures.ionos.mesh_tenant_id
    }

    inputs = {
      name = { value = jsonencode("${var.test_context.run_id}-k8s") }
      # The smallest node there is shows the node pool comes up, and keeps a nightly cluster cheap
      # on a contract other instances share.
      node_count  = { value = jsonencode(1) }
      node_cores  = { value = jsonencode(1) }
      node_ram_gb = { value = jsonencode(2) }
    }
  }
}

# The kubeconfig carries the cluster's admin token, and a failed assertion prints every value it
# reads into the test log. So the check runs here and only its verdict reaches the test.
output "kubeconfig_has_cluster" {
  # `try` because a failed run reports no kubeconfig, which is the assertion's to report.
  value = try(startswith(yamldecode(jsondecode(meshstack_building_block.this.status.outputs["kubeconfig"].value)).clusters[0].cluster.server, "https://"), false)
}
