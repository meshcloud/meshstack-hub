variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.meshstack.project_identifier_suffix) && can(var.test_context.meshstack.tag_schema.mandatory.project)
    error_message = "test_context must provide meshstack.project_identifier_suffix and meshstack.tag_schema.mandatory.project, which the test project needs."
  }

  validation {
    # `try` because `test_context` is untyped, so a hub run need not set `mode` at all.
    condition     = contains(["hub", "foundation"], try(var.test_context.mode, "hub"))
    error_message = "test_context.mode must be \"hub\" (the default) or \"foundation\"."
  }
}

# Only hub mode reads them: it builds the backplane with them. In foundation mode the published
# definition already holds its own. The runner exports them as TF_VAR_<name>.
variable "oci_user_ocid" {
  type        = string
  default     = null
  description = "OCID of a tenancy administrator the hub mode builds the backplane with."
}

variable "oci_fingerprint" {
  type        = string
  default     = null
  description = "Fingerprint of the API key of `oci_user_ocid`."
}

variable "oci_private_key" {
  type        = string
  sensitive   = true
  default     = null
  description = "PEM private key of the API key of `oci_user_ocid`."
}

locals {
  # `try` because `test_context` is untyped, so a hub run need not set `mode` at all.
  mode = try(var.test_context.mode, "hub")

  # Capped at 30 characters, and an instance may require a stage suffix such as `-dev`.
  project_identifier = "${var.test_context.run_id}-cmp${var.test_context.meshstack.project_identifier_suffix}"
}

module "platform" {
  source = "./modes/${local.mode}"

  test_context = var.test_context
  oci = {
    user_ocid   = var.oci_user_ocid
    fingerprint = var.oci_fingerprint
    private_key = var.oci_private_key
  }
}

resource "meshstack_project" "this" {
  metadata = {
    name               = local.project_identifier
    owned_by_workspace = var.test_context.workspace
  }

  spec = {
    display_name = "${var.test_context.run_id} OCI Compartment"
    tags         = var.test_context.meshstack.tag_schema.mandatory.project
  }
}

# The project has no members, so the groups stay empty and group membership goes untested: a smoke
# test has no OCI user to add.
#
# The compartment building block is the landing zone's mandatory one, so creating the tenant orders
# it. Its `compartment_id` is the tenant's platform tenant id, which makes waiting for the tenant
# wait for the run.
resource "meshstack_tenant" "this" {
  wait_for_completion = true
  wait_for_deletion   = true

  # Destroyed before the platform: the delete run deletes the compartment, and needs the definition.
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
      error_message = "Tenant ${self.metadata.uuid} got no platform tenant id: the compartment building block did not report its compartment. See its run in meshPanel."
    }
  }
}

data "meshstack_building_blocks" "tenant" {
  tenant_uuid = meshstack_tenant.this.metadata.uuid
}

output "compartment_building_block" {
  description = "The compartment building block the landing zone ordered on the tenant."
  value       = one(data.meshstack_building_blocks.tenant.building_blocks)
}

output "platform_tenant_id" {
  description = "Compartment OCID the building block reported back to meshStack as the tenant's platform tenant id."
  value       = meshstack_tenant.this.spec.platform_tenant_id
}

output "expected_compartment_name" {
  description = "The name the compartment must have: prefix, workspace and project."
  value       = "${module.platform.compartment_name_prefix}-${var.test_context.workspace}-${local.project_identifier}"
}
