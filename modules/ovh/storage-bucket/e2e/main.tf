variable "test_context" {
  type = object({
    workspace   = string
    run_id      = string
    hub_git_ref = string

    meshstack = object({
      project_identifier_suffix = string
    })
  })
  nullable = false

  # Only the hub mode exists, for the reason modules/ovh/project/e2e gives: the bucket needs a tenant
  # with an OVHcloud project, and a long-lived fixture tenant would point at the project the first
  # run deleted. So the test builds that tenant itself with the OVHcloud Project building block.
}

# The runner exports them as TF_VAR_<name>. The OVHcloud provider is not configured here: both
# building blocks receive them as static inputs of their definitions.
variable "ovh_application_key" {
  type      = string
  default   = null
  sensitive = true
}

variable "ovh_application_secret" {
  type      = string
  default   = null
  sensitive = true
}

variable "ovh_consumer_key" {
  type      = string
  default   = null
  sensitive = true

  validation {
    condition     = alltrue([for secret in [var.ovh_application_key, var.ovh_application_secret, var.ovh_consumer_key] : secret != null])
    error_message = "ovh_application_key, ovh_application_secret and ovh_consumer_key must be set; the runner exports them as TF_VAR_<name>."
  }
}

locals {
  # Capped at 30 characters, and the instance requires a stage suffix, which the test context
  # publishes.
  project_identifier = "${var.test_context.run_id}-prj${var.test_context.meshstack.project_identifier_suffix}"

  # A platform identifier can never be reused in meshStack, not even after deletion.
  platform_identifier = "${var.test_context.run_id}-ovh"

  bucket_name = "${var.test_context.run_id}-bucket"

  # Tags the test workspace requires. The landing zone offers every value so it accepts the
  # project's narrower selection.
  landingzone_tags = {
    confidentiality = ["Public", "Internal", "Confidential"]
    environment     = ["dev", "qa", "prod"]
  }

  project_tags = {
    confidentiality = ["Public"]
    environment     = ["dev"]
  }
}

# The tenant's OVHcloud project, see modules/ovh/project/e2e.
module "ovh_project" {
  source = "../../project"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    tags = {
      landingzone    = local.landingzone_tags
      building_block = {}
    }
    platform_identifier = local.platform_identifier
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} OVHcloud Project"

  ovh_platform_type_create       = true
  ovh_platform_type              = upper("${var.test_context.run_id}-OVH")
  ovh_platform_type_display_name = "${var.test_context.run_id} OVHcloud"

  ovh_application_key     = var.ovh_application_key
  ovh_application_secret  = var.ovh_application_secret
  ovh_consumer_key        = var.ovh_consumer_key
  ovh_credentials_version = "1"
}

module "ovh_storage_bucket" {
  source = "../"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    # The platform type the test created, not the default OVH one.
    supported_platforms = [{ name = module.ovh_project.platform_type_name }]
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} OVHcloud Object Storage Bucket"

  ovh_application_key     = var.ovh_application_key
  ovh_application_secret  = var.ovh_application_secret
  ovh_consumer_key        = var.ovh_consumer_key
  ovh_credentials_version = "1"
}

resource "meshstack_project" "this" {
  metadata = {
    name               = local.project_identifier
    owned_by_workspace = var.test_context.workspace
  }

  spec = {
    display_name = "${var.test_context.run_id} OVHcloud Storage Bucket"
    tags         = local.project_tags
  }
}

resource "meshstack_tenant" "this" {
  # The landing zone has to outlive the tenant's delete run.
  depends_on = [module.ovh_project]

  # On destroy, wait: meshStack deletes tenants asynchronously and refuses to delete the project
  # while its tenant is still being deleted.
  wait_for_completion = false
  wait_for_deletion   = true

  metadata = {
    owned_by_workspace = var.test_context.workspace
    owned_by_project   = meshstack_project.this.metadata.name
  }

  spec = {
    platform_ref     = module.ovh_project.platform_ref
    landing_zone_ref = module.ovh_project.landingzone_ref
  }
}

resource "meshstack_building_block" "project" {
  # Also orders teardown: the delete run deletes the OVHcloud project and needs the definition, its
  # credentials and the tenant to still exist.
  depends_on = [module.ovh_project, meshstack_tenant.this]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.ovh_project.building_block_definition.version_ref

    display_name = "${var.test_context.run_id} OVHcloud Project"
    target_ref   = meshstack_tenant.this.ref

    inputs = {}
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

resource "meshstack_building_block" "this" {
  # The bucket needs the project, whose id the project building block sets as the platform tenant
  # id. Teardown runs the other way round: the bucket's delete run, with its empty check, finishes
  # before the project is deleted.
  depends_on = [module.ovh_storage_bucket, meshstack_building_block.project]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.ovh_storage_bucket.building_block_definition.version_ref

    display_name = "${var.test_context.run_id} OVHcloud Object Storage Bucket"
    target_ref   = meshstack_tenant.this.ref

    inputs = {
      bucket_name       = { value = jsonencode(local.bucket_name) }
      enable_versioning = { value = jsonencode(true) }
    }
  }
}

output "bucket_building_block" {
  description = "The OVHcloud Object Storage Bucket building block ordered for the test tenant."
  value       = meshstack_building_block.this
}

output "expected_bucket_name" {
  description = "Bucket name the test orders."
  value       = local.bucket_name
}

output "project_id" {
  description = "OVHcloud project id the project building block created."
  value       = jsondecode(meshstack_building_block.project.status.outputs["project_id"].value)
}
