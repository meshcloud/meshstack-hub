variable "bbd_display_name" {
  type        = string
  default     = null
  description = "Overrides the name of the marketplace entry application teams see in the catalog."
}

variable "bbd_description" {
  type        = string
  default     = null
  description = "Overrides the one-line description shown next to the marketplace entry."
}

variable "bbd_readme" {
  type        = string
  default     = null
  description = "Overrides the markdown readme shown in the marketplace before ordering."
}

variable "oci_tenancy_ocid" {
  type        = string
  description = "OCID of the OCI tenancy the compartments are created in."
}

variable "oci_region" {
  type        = string
  default     = "eu-frankfurt-1"
  description = "OCI region the building block signs in to and the console links open."
}

variable "oci_compartment_name_prefix" {
  type        = string
  description = "Prefix of every compartment name, which is `<prefix>-<workspace>-<project>`. Tells apart the compartments of several meshStack instances in one tenancy."
}

variable "oci_landing_zones" {
  type = map(object({
    display_name   = string
    description    = string
    compartment_id = string
    environments   = optional(map(string), {})
  }))
  description = <<-EOT
  Landing zones to create, keyed by the suffix of their name `<platform_identifier>-<key>`.
  `compartment_id`: parent compartment of the compartments of the landing zone's projects.
  `environments`: per lowercase value of the project tag `oci_environment_tag_key`, a parent compartment that replaces `compartment_id`.
  EOT

  validation {
    condition     = length(var.oci_landing_zones) > 0
    error_message = "oci_landing_zones needs at least one landing zone."
  }
}

variable "oci_environment_tag_key" {
  type        = string
  default     = null
  description = "Key of the meshStack project tag whose first value picks a compartment from a landing zone's `environments`. Null when no landing zone has environments."
}

variable "oci_backplane_name" {
  type        = string
  default     = null
  description = "Name of the OCI user and group the building block signs in as, unique in the tenancy. Defaults to `mesh-<platform_identifier>-compartment`."
}

variable "oci_backplane_email" {
  type        = string
  default     = null
  description = "Email of the OCI user the building block signs in as. Tenancies with identity domains require one."
}

variable "oci_platform_type" {
  type        = string
  default     = "OCI"
  description = "Name of the custom meshStack platform type the platform is registered as: uppercase letters, digits and dashes."
}

variable "oci_platform_type_display_name" {
  type        = string
  default     = "Oracle Cloud Infrastructure"
  description = "Display name of the platform type when `oci_platform_type_create` is true. meshStack requires it to be unique across the instance, like the name."
}

variable "oci_platform_type_create" {
  type        = bool
  default     = false
  description = "Create the platform type named `oci_platform_type`. Leave false when it already exists in the meshStack instance; a platform type name is unique across the instance."
}

variable "meshstack" {
  type = object({
    owning_workspace_identifier = string
    tags = optional(object({
      landingzone    = map(list(string))
      building_block = map(list(string))
    }), { landingzone = {}, building_block = {} })
    location_name       = optional(string, "global")
    platform_identifier = optional(string, "oci")
    runner_ref = optional(object({
      kind = string
      uuid = string
    }))
    supported_platforms = optional(list(object({
      kind = optional(string)
      name = optional(string)
      uuid = optional(string)
    })))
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

output "building_block_definition" {
  description = "BBD is consumed in building block compositions."
  value = {
    uuid        = meshstack_building_block_definition.this.metadata.uuid
    version_ref = var.hub.bbd_draft ? meshstack_building_block_definition.this.version_latest : meshstack_building_block_definition.this.version_latest_release
  }
}

output "platform_type_name" {
  description = "Name of the platform type the platform is registered as, for definitions that support it."
  value       = local.platform_type_ref.name
}

output "platform_ref" {
  description = "Reference to the meshPlatform this integration creates, for compositions that create meshTenants on it."
  value       = meshstack_platform.this.ref
}

output "landingzone_refs" {
  description = "References to the created landing zones, keyed like `oci_landing_zones`."
  value       = { for key, lz in meshstack_landingzone.this : key => lz.ref }
}

module "backplane" {
  source = "github.com/meshcloud/meshstack-hub//modules/oci/application-compartment/backplane?ref=${var.hub.git_ref}"

  tenancy_ocid = var.oci_tenancy_ocid
  name         = coalesce(var.oci_backplane_name, "mesh-${var.meshstack.platform_identifier}-compartment")
  email        = var.oci_backplane_email
  parent_compartment_ids = flatten([
    for lz in var.oci_landing_zones : concat([lz.compartment_id], values(lz.environments))
  ])
}

locals {
  # Either the platform type this integration creates, or the existing one it names. The ref makes
  # the platform and the definition wait for a type created in the same apply.
  platform_type_ref = var.oci_platform_type_create ? meshstack_platform_type.this.ref : { kind = "meshPlatformType", name = var.oci_platform_type }

  # Keyed by landing zone name, which the building block reads from its tenant. Built from the name
  # rather than read from meshstack_landingzone.this, which depends on the definition.
  parent_compartments = {
    for key, lz in var.oci_landing_zones : "${var.meshstack.platform_identifier}-${key}" => {
      compartment_id = lz.compartment_id
      environments   = lz.environments
    }
  }

  environment_input = var.oci_environment_tag_key == null ? {} : {
    environment = {
      display_name    = "Environment"
      description     = "Values of the project tag that picks a compartment from the landing zone's environments."
      type            = "CODE"
      assignment_type = "TAG"
      argument        = jsonencode("PROJECT.${var.oci_environment_tag_key}")
      display_order   = 60
    }
  }
}

resource "meshstack_platform_type" "this" {
  lifecycle {
    enabled = var.oci_platform_type_create
  }

  metadata = {
    name               = var.oci_platform_type
    owned_by_workspace = var.meshstack.owning_workspace_identifier
  }

  spec = {
    display_name     = var.oci_platform_type_display_name
    default_endpoint = "https://cloud.oracle.com"
    icon             = "data:image/png;base64,${filebase64("${path.module}/buildingblock/logo.png")}"
  }
}

resource "meshstack_platform" "this" {
  metadata = {
    name               = var.meshstack.platform_identifier
    owned_by_workspace = var.meshstack.owning_workspace_identifier
  }

  lifecycle {
    ignore_changes = [spec.availability]
  }

  spec = {
    display_name = "OCI Compartment"
    description  = "Create an Oracle Cloud Infrastructure compartment with role-based access for your project's members."
    endpoint     = "https://cloud.oracle.com"

    documentation_url = "https://hub.meshcloud.io/platforms/oci"

    location_ref = {
      name = var.meshstack.location_name
    }

    availability = {
      restriction              = "PRIVATE"
      publication_state        = "UNPUBLISHED"
      restricted_to_workspaces = [var.meshstack.owning_workspace_identifier]
    }

    config = {
      custom = {
        platform_type_ref = local.platform_type_ref
        metering = {
          processing = {
            compact_timelines_after_days = 30
            delete_raw_data_after_days   = 65
          }
        }
      }
    }
  }
}

resource "meshstack_landingzone" "this" {
  for_each = var.oci_landing_zones

  metadata = {
    name               = "${var.meshstack.platform_identifier}-${each.key}"
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags.landingzone
  }

  spec = {
    display_name                  = each.value.display_name
    description                   = each.value.description
    info_link                     = "https://hub.meshcloud.io/platforms/oci"
    automate_deletion_approval    = true
    automate_deletion_replication = true

    platform_ref = meshstack_platform.this.ref

    platform_properties = {
      custom = {}
    }

    mandatory_building_block_refs = [meshstack_building_block_definition.this.ref]
  }
}

resource "meshstack_building_block_definition" "this" {
  lifecycle {
    precondition {
      condition     = var.oci_environment_tag_key != null || alltrue([for lz in var.oci_landing_zones : length(lz.environments) == 0])
      error_message = "A landing zone with environments needs oci_environment_tag_key, the project tag that picks one."
    }
  }

  metadata = {
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags.building_block
  }

  spec = {
    display_name              = coalesce(var.bbd_display_name, "OCI Compartment")
    symbol                    = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/oci/application-compartment/buildingblock/logo.png"
    description               = coalesce(var.bbd_description, "Creates the OCI compartment behind a meshStack project, with one IAM group per project role.")
    support_url               = "https://docs.oracle.com/iaas/Content/Identity/compartments/managingcompartments.htm"
    target_type               = "TENANT_LEVEL"
    run_transparency          = true
    supported_platforms       = coalesce(var.meshstack.supported_platforms, [{ kind = null, name = local.platform_type_ref.name, uuid = null }])
    use_in_landing_zones_only = true

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    This building block creates the Oracle Cloud Infrastructure compartment behind your meshStack
    project and gives everyone on your meshStack project access to it, with the role they hold there.

    ## 🎯 When to use it

    It runs automatically for every meshStack project created in an OCI landing zone — you do not
    order it yourself. Manage access by adding or removing people on your meshStack project.

    ## 💡 Usage examples

    **Example 1: Start a new workload**
    You create a meshStack project in the Cloud-Native landing zone with the environment tag `dev`.
    A compartment named after your workspace and project appears below the landing zone's dev
    compartment, where you create your instances, networks and buckets.

    **Example 2: Give a colleague read access**
    You add a colleague as reader on your meshStack project. With the next run they can see
    everything in the compartment but change nothing.

    ## 🔑 Signing in

    You sign in to the [OCI Console](https://cloud.oracle.com) with your company account. Access
    follows your highest project role: reader reads everything, user manages instances, networks,
    volumes, buckets and load balancers, admin manages all resources in the compartment. If you have
    never signed in to OCI before, sign in once and ask a project admin to run the building block
    again, so that you join your group.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Create the compartment, its groups and policy | ✅ | ❌ |
    | Decide where the landing zones place compartments | ✅ | ❌ |
    | Decide who is on the meshStack project, and with which role | ❌ | ✅ |
    | Build and run workloads inside the compartment | ❌ | ✅ |
    | Empty the compartment before deleting the project | ❌ | ✅ |
    EOT
    ))
  }

  version_spec = {
    draft         = var.hub.bbd_draft
    deletion_mode = "DELETE"
    runner_ref    = var.meshstack.runner_ref

    implementation = {
      terraform = {
        terraform_version              = "~> 1.12"
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "modules/oci/application-compartment/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = merge(local.environment_input, {
      tenancy_ocid = {
        display_name    = "Tenancy OCID"
        description     = "OCI tenancy the compartment is created in."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.oci_tenancy_ocid)
        display_order   = 10
      }

      region = {
        display_name    = "Region"
        description     = "OCI region the building block signs in to."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.oci_region)
        display_order   = 20
      }

      compartment_name_prefix = {
        display_name    = "Compartment Name Prefix"
        description     = "Prefix of the compartment name."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.oci_compartment_name_prefix)
        display_order   = 30
      }

      parent_compartments = {
        display_name    = "Parent Compartments"
        description     = "Parent compartment per landing zone, and per environment where a landing zone separates them."
        type            = "CODE"
        assignment_type = "STATIC"
        # jsonencode twice is correct, see https://registry.terraform.io/providers/meshcloud/meshstack/latest/docs/resources/building_block_definition#argument-1
        argument      = jsonencode(jsonencode(local.parent_compartments))
        display_order = 40
      }

      landing_zone = {
        display_name    = "Landing Zone"
        description     = "Identifier of the landing zone of the tenant the compartment is created for."
        type            = "STRING"
        assignment_type = "LANDING_ZONE_IDENTIFIER"
        display_order   = 50
      }

      workspace_identifier = {
        display_name    = "Workspace Identifier"
        description     = "Part of the compartment name after the prefix."
        type            = "STRING"
        assignment_type = "WORKSPACE_IDENTIFIER"
        display_order   = 70
      }

      project_identifier = {
        display_name    = "Project Identifier"
        description     = "Last part of the compartment name."
        type            = "STRING"
        assignment_type = "PROJECT_IDENTIFIER"
        display_order   = 80
      }

      users = {
        display_name    = "Users"
        description     = "Project users with role assignments from meshStack."
        type            = "CODE"
        assignment_type = "USER_PERMISSIONS"
        display_order   = 90
      }

      OCI_USER_OCID = {
        display_name    = "OCI User OCID"
        description     = "OCI user the building block signs in as."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(module.backplane.user_ocid)
        display_order   = 100
      }

      OCI_FINGERPRINT = {
        display_name    = "OCI API Key Fingerprint"
        description     = "Fingerprint of the user's API key."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(module.backplane.fingerprint)
        display_order   = 110
      }

      OCI_PRIVATE_KEY = {
        display_name    = "OCI API Private Key"
        description     = "PEM private key of the user's API key."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        display_order   = 120
        sensitive = {
          argument = {
            secret_value   = module.backplane.private_key
            secret_version = nonsensitive(sha256(module.backplane.private_key))
          }
        }
      }
    })

    outputs = {
      console_url = {
        display_name    = "Open in OCI Console"
        type            = "STRING"
        assignment_type = "SIGN_IN_URL"
      }

      compartment_id = {
        display_name    = "Compartment OCID"
        type            = "STRING"
        assignment_type = "PLATFORM_TENANT_ID"
      }

      compartment_name = {
        display_name    = "Compartment Name"
        type            = "STRING"
        assignment_type = "NONE"
      }

      summary = {
        display_name    = "Summary"
        type            = "STRING"
        assignment_type = "SUMMARY"
      }
    }
  }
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
