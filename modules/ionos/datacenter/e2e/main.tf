variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.meshstack.project_identifier_suffix)
    error_message = "test_context must provide meshstack.project_identifier_suffix, the stage suffix project identifiers need."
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
  description = "Administrator of the IONOS Cloud contract the test creates datacenters in, with two-factor authentication off."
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

  # Capped at 30 characters, and the instance requires a stage suffix such as `-dev`.
  project_identifier = "${var.test_context.run_id}-dc${var.test_context.meshstack.project_identifier_suffix}"

  # Tags the smoke-test workspace requires on projects.
  project_tags = {
    confidentiality = ["Public"]
    environment     = ["dev"]
  }
}

module "platform" {
  source = "./modes/${local.mode}"

  test_context = var.test_context
  ionos = {
    username = var.ionos_username
    password = var.ionos_password
  }
}

resource "meshstack_project" "this" {
  metadata = {
    name               = local.project_identifier
    owned_by_workspace = var.test_context.workspace
  }

  spec = {
    display_name = "${var.test_context.run_id} IONOS Cloud Datacenter"
    tags         = local.project_tags
  }
}

# The project has no members, so the pre-run script creates no IONOS Cloud user: a smoke test must
# not leave real users behind, and IONOS Cloud keeps a deleted user's email reserved. The groups
# stay empty, which leaves user creation and group membership untested.
#
# The datacenter building block is the landing zone's mandatory one, so creating the tenant orders
# it. Its `datacenter_id` is the tenant's platform tenant id, which makes waiting for the tenant
# wait for the run.
resource "meshstack_tenant" "this" {
  wait_for_completion = true
  wait_for_deletion   = true

  # Destroyed before the platform: the delete run deletes the datacenter, and needs the definition.
  depends_on = [module.platform]

  metadata = {
    owned_by_workspace = var.test_context.workspace
    owned_by_project   = meshstack_project.this.metadata.name
  }

  spec = {
    platform_ref     = module.platform.platform_ref
    landing_zone_ref = module.platform.landingzone_ref
  }

  lifecycle {
    postcondition {
      condition     = self.spec.platform_tenant_id != null
      error_message = "Tenant ${self.metadata.uuid} got no platform tenant id: the datacenter building block did not report its datacenter. See its run in meshPanel."
    }
  }
}

data "meshstack_building_blocks" "tenant" {
  tenant_uuid = meshstack_tenant.this.metadata.uuid
}

output "datacenter_building_block" {
  description = "The datacenter building block the landing zone ordered on the tenant."
  value       = one(data.meshstack_building_blocks.tenant.building_blocks)
}

output "platform_tenant_id" {
  description = "Datacenter id the building block reported back to meshStack as the tenant's platform tenant id."
  value       = meshstack_tenant.this.spec.platform_tenant_id
}

output "expected_datacenter_name" {
  description = "The name the datacenter must have: prefix, workspace and project."
  value       = join("-", compact([module.platform.datacenter_name_prefix, var.test_context.workspace, local.project_identifier]))
}
