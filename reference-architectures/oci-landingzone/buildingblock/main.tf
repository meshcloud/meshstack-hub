locals {
  # The provider reads a ref without a uuid as unknown, not as the shared runner.
  runner_ref = var.runner_ref.uuid == null ? null : var.runner_ref

  # The meshPanel Tags form sends each tag map as a list of {key, values} entries.
  tags = {
    landingzone    = { for e in var.tags.landingzone : e.key => e.values }
    building_block = { for e in var.tags.building_block : e.key => e.values }
  }

  console_url = "https://cloud.oracle.com/identity/compartments/${var.root_compartment_id}?region=${var.oci_region}"

  compartment_urls = {
    cloud_native = "https://cloud.oracle.com/identity/compartments/${oci_identity_compartment.cloud_native.id}?region=${var.oci_region}"
    sandbox      = "https://cloud.oracle.com/identity/compartments/${oci_identity_compartment.sandbox.id}?region=${var.oci_region}"
  }
}

resource "meshstack_location" "this" {
  lifecycle {
    enabled = !var.use_global_location
  }

  metadata = {
    name               = var.platform_identifier
    owned_by_workspace = var.workspace
  }

  spec = {
    display_name = var.platform_identifier
    description  = "OCI location created by the OCI Landing Zone."
  }
}

# One compartment per landing zone below the root compartment. Cloud-Native separates its
# environments into compartments of their own, Sandbox keeps every project side by side.
resource "oci_identity_compartment" "cloud_native" {
  compartment_id = var.root_compartment_id
  name           = "${var.platform_identifier}-cloud-native"
  description    = "Cloud-Native landing zone of meshStack platform ${var.platform_identifier}: one compartment per environment"

  # OCI refuses to delete a compartment that still holds project compartments.
  enable_delete = true
}

resource "oci_identity_compartment" "environment" {
  for_each = toset(var.environments)

  compartment_id = oci_identity_compartment.cloud_native.id
  name           = each.key
  description    = "${each.key} environment of the Cloud-Native landing zone of meshStack platform ${var.platform_identifier}"
  enable_delete  = true
}

resource "oci_identity_compartment" "sandbox" {
  compartment_id = var.root_compartment_id
  name           = "${var.platform_identifier}-sandbox"
  description    = "Sandbox landing zone of meshStack platform ${var.platform_identifier}"
  enable_delete  = true
}

resource "oci_audit_configuration" "this" {
  lifecycle {
    enabled = var.audit_retention_days != null
  }

  compartment_id        = var.oci_tenancy_ocid
  retention_period_days = var.audit_retention_days
}

module "compartment_integration" {
  source = "github.com/meshcloud/meshstack-hub//modules/oci/application-compartment?ref=${var.hub.git_ref}"

  oci_tenancy_ocid            = var.oci_tenancy_ocid
  oci_region                  = var.oci_region
  oci_compartment_name_prefix = var.platform_identifier
  oci_environment_tag_key     = var.environment_tag_key
  oci_backplane_name          = "mesh-${var.platform_identifier}-compartment"
  oci_backplane_email         = var.backplane_email

  oci_landing_zones = {
    cloud-native = {
      display_name   = "OCI Cloud-Native"
      description    = "OCI compartments for production-ready workloads, placed in the compartment of the project's environment."
      compartment_id = oci_identity_compartment.cloud_native.id
      environments   = { for env, c in oci_identity_compartment.environment : env => c.id }
    }
    sandbox = {
      display_name   = "OCI Sandbox"
      description    = "OCI compartments for experiments and prototypes, side by side whatever the project's environment."
      compartment_id = oci_identity_compartment.sandbox.id
    }
  }

  # The display name is unique across the meshStack instance too, like the name.
  oci_platform_type              = var.platform_type
  oci_platform_type_display_name = var.platform_type == "OCI" ? "Oracle Cloud Infrastructure" : "Oracle Cloud Infrastructure (${var.platform_type})"
  oci_platform_type_create       = var.platform_type_create

  hub = var.hub

  meshstack = {
    owning_workspace_identifier = var.workspace
    runner_ref                  = local.runner_ref
    location_name               = var.use_global_location ? "global" : meshstack_location.this.metadata.name
    platform_identifier         = var.platform_identifier
    tags = {
      landingzone    = local.tags.landingzone
      building_block = local.tags.building_block
    }
  }
}
