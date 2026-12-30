variable "test_context" {
  type = object({
    hub_git_ref = string
    workspace   = string
    run_id      = string

    meshstack = object({
      tag_schema = object({
        mandatory = object({
          project = map(list(string))
        })
      })
    })

    fixtures = object({
      oci = object({
        tenancy_ocid = string
        region       = string

        # A compartment each run creates its landing zone compartment below, so a leftover never
        # lands in the rest of the tenancy.
        root_compartment_id = string
      })
    })
  })
  nullable = false
}

variable "oci" {
  type = object({
    user_ocid   = string
    fingerprint = string
    private_key = string
  })
  sensitive = true
  nullable  = false

  validation {
    # `nullable = false` rejects only the whole object, so check the attributes.
    condition     = alltrue([for v in values(var.oci) : v != null])
    error_message = "Hub mode builds the backplane, which needs TF_VAR_oci_user_ocid, TF_VAR_oci_fingerprint and TF_VAR_oci_private_key."
  }
}

provider "oci" {
  tenancy_ocid = var.test_context.fixtures.oci.tenancy_ocid
  region       = var.test_context.fixtures.oci.region
  user_ocid    = var.oci.user_ocid
  fingerprint  = var.oci.fingerprint
  private_key  = var.oci.private_key
}

resource "oci_identity_compartment" "landing_zone" {
  compartment_id = var.test_context.fixtures.oci.root_compartment_id
  name           = "${var.test_context.run_id}-oci"
  description    = "Landing zone compartment of smoke test ${var.test_context.run_id}"
  enable_delete  = true
}

module "compartment" {
  source = "../../../"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace

    # A platform identifier can never be reused in meshStack, not even after the platform is
    # deleted, so it must be unique per run.
    platform_identifier = "${var.test_context.run_id}-oci"

    tags = {
      # A landing zone has to offer every value a project assigned to it carries.
      landingzone    = var.test_context.meshstack.tag_schema.mandatory.project
      building_block = {}
    }
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} OCI Compartment"

  oci_tenancy_ocid            = var.test_context.fixtures.oci.tenancy_ocid
  oci_region                  = var.test_context.fixtures.oci.region
  oci_compartment_name_prefix = "smoke"
  oci_landing_zones = {
    default = {
      display_name   = "${var.test_context.run_id} OCI"
      description    = "Landing zone of smoke test ${var.test_context.run_id}."
      compartment_id = oci_identity_compartment.landing_zone.id
    }
  }

  oci_backplane_name  = "${var.test_context.run_id}-oci-bp"
  oci_backplane_email = "${var.test_context.run_id}@example.com"

  # A type of its own: its name and display name are unique across the instance.
  oci_platform_type              = upper("${var.test_context.run_id}-oci")
  oci_platform_type_display_name = "${var.test_context.run_id} Oracle Cloud Infrastructure"
  oci_platform_type_create       = true
}

output "platform_ref" {
  value = module.compartment.platform_ref
}

output "landingzone_ref" {
  value = module.compartment.landingzone_refs["default"]
}

output "compartment_name_prefix" {
  value = "smoke"
}
