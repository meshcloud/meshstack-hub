variable "oci_tenancy_ocid" {
  type        = string
  description = "OCID of the OCI tenancy the compartments are created in."
}

variable "oci_compartment_name_prefix" {
  type        = string
  description = "Prefix of every compartment name, which is `<prefix>-<workspace>-<project>`."
}

variable "oci_parent_compartment_id" {
  type        = string
  description = "OCID of the compartment the compartments of the default landing zone's projects are created in."
}

variable "meshstack" {
  type = object({
    owning_workspace_identifier = string
  })
  description = "Shared meshStack context, see docs."
}

variable "hub" {
  type = object({
    git_ref   = optional(string, "main")
    bbd_draft = optional(bool, true)
  })
  const = true
  default = {
    git_ref   = "main"
    bbd_draft = true
  }
  description = <<-EOT
  `git_ref`: Hub release reference. Set to a tag (e.g. 'v1.2.3') or branch or commit sha of meshcloud/meshstack-hub repo.
  `bbd_draft`: If true, the building block definition version is kept in draft mode.
  EOT
}

output "platform_ref" {
  description = "Reference to the meshPlatform this integration creates."
  value       = module.application_compartment.platform_ref
}

output "landingzone_ref" {
  description = "Reference to the default landing zone."
  value       = module.application_compartment.landingzone_refs["default"]
}

# The platform, its landing zone and the compartment building block definition all come from one
# module: every OCI tenant in meshStack is a compartment.
module "application_compartment" {
  source = "github.com/meshcloud/meshstack-hub//modules/oci/application-compartment?ref=${var.hub.git_ref}"

  oci_tenancy_ocid            = var.oci_tenancy_ocid
  oci_compartment_name_prefix = var.oci_compartment_name_prefix
  oci_platform_type_create    = true

  oci_landing_zones = {
    default = {
      display_name   = "OCI Compartment"
      description    = "Creates an OCI compartment with groups mapped from meshStack project roles."
      compartment_id = var.oci_parent_compartment_id
    }
  }

  meshstack = var.meshstack
  hub       = var.hub
}

terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.3, < 0.30"
    }
    oci = {
      source  = "oracle/oci"
      version = ">= 7.32.0, < 10"
    }
  }
}
