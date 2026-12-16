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
  description = "Administrator of the IONOS Cloud contract the test creates the registry in, with two-factor authentication off."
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

  # Registry names are unique across IONOS Cloud, and the run id starts with a letter as they must.
  registry_name = "${var.test_context.run_id}-cr"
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
  # Also orders teardown: the delete run deletes the registry, and needs the definition.
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name = "${var.test_context.run_id} IONOS Cloud Container Registry"
    target_ref = {
      kind = "meshTenant"
      uuid = var.test_context.fixtures.ionos.mesh_tenant_id
    }

    inputs = {
      registry_name          = { value = jsonencode(local.registry_name) }
      vulnerability_scanning = { value = jsonencode(false) }
    }
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

# A registry answers an anonymous request to its API root with 401, which shows that the host the
# building block reports serves a registry.
data "http" "registry" {
  url = "https://${jsondecode(meshstack_building_block.this.status.outputs["registry_host"].value)}/v2/"
}

output "registry_name" {
  description = "The name the registry must have."
  value       = local.registry_name
}

output "registry_status_code" {
  description = "Status of an anonymous request to the registry's API root."
  value       = data.http.registry.status_code
}
