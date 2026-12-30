variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition = alltrue([
      can(var.test_context.workspace),
      can(var.test_context.run_id),
      can(var.test_context.hub_git_ref),
      can(var.test_context.meshstack.tag_schema.mandatory.project),
    ])
    error_message = "test_context must provide workspace, run_id, hub_git_ref and meshstack.tag_schema.mandatory.project."
  }

  validation {
    condition = alltrue([
      can(var.test_context.fixtures.oci.tenancy_ocid),
      can(var.test_context.fixtures.oci.region),
      can(var.test_context.fixtures.oci.root_compartment_id),
    ])
    error_message = "test_context must provide fixtures.oci.tenancy_ocid, .region and .root_compartment_id."
  }

  validation {
    # try: a hub run need not set `mode`. The architecture creates a platform of its own, which a
    # foundation runs once, not per smoke test.
    condition     = try(var.test_context.mode, "hub") == "hub"
    error_message = "test_context.mode must be \"hub\" (the default); this test has no foundation mode."
  }
}

# The API key of a tenancy administrator, which the architecture takes as inputs. The runner
# exports them as TF_VAR_<name>.
variable "oci_user_ocid" {
  type    = string
  default = null
}

variable "oci_fingerprint" {
  type    = string
  default = null
}

variable "oci_private_key" {
  type      = string
  sensitive = true
  default   = null
}

locals {
  oci = var.test_context.fixtures.oci

  # A platform identifier can never be reused in meshStack, so it is unique per run.
  platform_identifier = "${var.test_context.run_id}-ocilz"
}

module "oci_landingzone" {
  source = "../"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} OCI Landing Zone"
}

resource "meshstack_building_block" "this" {
  depends_on = [module.oci_landingzone]

  wait_for_completion = true

  # OCI takes minutes to delete a compartment, and the delete run deletes six of them.
  timeouts = {
    create = "30m"
    delete = "60m"
  }

  spec = {
    building_block_definition_version_ref = module.oci_landingzone.building_block_definition.version_ref

    display_name = "${var.test_context.run_id} OCI Landing Zone"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = {
      platform_identifier  = { value = jsonencode(local.platform_identifier) }
      platform_type        = { value = jsonencode(upper(local.platform_identifier)) }
      platform_type_create = { value = jsonencode(true) }
      use_global_location  = { value = jsonencode(true) }

      oci_tenancy_ocid = { value = jsonencode(local.oci.tenancy_ocid) }
      oci_region       = { value = jsonencode(local.oci.region) }
      oci_user_ocid    = { value = jsonencode(var.oci_user_ocid) }
      oci_fingerprint  = { value = jsonencode(var.oci_fingerprint) }
      oci_private_key = { sensitive = {
        secret_value   = var.oci_private_key
        secret_version = nonsensitive(sha256(var.oci_private_key))
      } }

      root_compartment_id = { value = jsonencode(local.oci.root_compartment_id) }
      backplane_email     = { value = jsonencode("${var.test_context.run_id}@example.com") }

      environments        = { value = jsonencode(["dev"]) }
      environment_tag_key = { value = jsonencode("environment") }

      # Audit retention and the identity provider stay unset: both are settings of the whole tenancy,
      # which a smoke test shares with everything else in it.

      tags = { value = jsonencode(jsonencode({
        # A landing zone has to offer every value a project assigned to it carries.
        landingzone    = [for key, values in var.test_context.meshstack.tag_schema.mandatory.project : { key = key, values = values }]
        building_block = []
      })) }
    }
  }

  lifecycle {
    precondition {
      condition     = var.oci_user_ocid != null && var.oci_fingerprint != null && var.oci_private_key != null
      error_message = "Set TF_VAR_oci_user_ocid, TF_VAR_oci_fingerprint and TF_VAR_oci_private_key, the API key of a tenancy administrator."
    }
  }
}
