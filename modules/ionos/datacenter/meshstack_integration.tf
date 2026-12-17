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

variable "ionos_username" {
  type        = string
  description = "Username of a contract administrator, which the building block signs in as. Only administrators can create users and manage groups. Two-factor authentication must be off for it, or the API rejects its password."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  description = "Password of `ionos_username`."
}

variable "ionos_location" {
  type        = string
  default     = "de/fra"
  description = "IONOS Cloud location datacenters are created in."
}

variable "ionos_datacenter_name_prefix" {
  type        = string
  default     = ""
  description = "Prefix of every datacenter name, which is `<prefix>-<workspace>-<project>`. Tells apart the datacenters of several meshStack instances that share one contract. Empty for none."
}

variable "ionos_service_group_ids" {
  type        = list(string)
  default     = []
  nullable    = false
  description = "IONOS Cloud groups every datacenter is also shared with, with edit privilege, for the service building blocks' user."
}

variable "ionos_user_force_sec_auth" {
  type        = bool
  default     = true
  description = "Require two-factor authentication from the IONOS Cloud users the building block creates."
}

variable "ionos_platform_type" {
  type        = string
  default     = "IONOS"
  description = "Name of the custom meshStack platform type the platform is registered as: uppercase letters, digits and dashes."
}

variable "ionos_platform_type_display_name" {
  type        = string
  default     = "IONOS Cloud"
  description = "Display name of the platform type when `ionos_platform_type_create` is true. meshStack requires it to be unique across the instance, like the name."
}

variable "ionos_platform_type_create" {
  type        = bool
  default     = false
  description = "Create the platform type named `ionos_platform_type`. Leave false when it already exists in the meshStack instance; a platform type name is unique across the instance."
}

variable "meshstack" {
  type = object({
    owning_workspace_identifier = string
    tags = optional(object({
      landingzone    = map(list(string))
      building_block = map(list(string))
    }), { landingzone = {}, building_block = {} })
    location_name       = optional(string, "global")
    platform_identifier = optional(string, "ionos")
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
  `bbd_draft`: If true, allows changing the building block definition for upgrading dependent building blocks.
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

output "landingzone_ref" {
  description = "Reference to the default landing zone."
  value       = meshstack_landingzone.this.ref
}

locals {
  # Either the platform type this integration creates, or the existing one it names. The ref makes
  # the platform and the definition wait for a type created in the same apply.
  platform_type_ref = var.ionos_platform_type_create ? meshstack_platform_type.this.ref : { kind = "meshPlatformType", name = var.ionos_platform_type }
}

resource "meshstack_platform_type" "this" {
  lifecycle {
    enabled = var.ionos_platform_type_create
  }

  metadata = {
    name               = var.ionos_platform_type
    owned_by_workspace = var.meshstack.owning_workspace_identifier
  }

  spec = {
    display_name     = var.ionos_platform_type_display_name
    default_endpoint = "https://dcd.ionos.com"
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
    display_name = "IONOS Cloud Datacenter"
    description  = "Create an IONOS Cloud virtual datacenter with role-based access for your project's members."
    endpoint     = "https://dcd.ionos.com"

    documentation_url = "https://hub.meshcloud.io/platforms/ionos"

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
  metadata = {
    name               = "${var.meshstack.platform_identifier}-default"
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags.landingzone
  }

  spec = {
    display_name                  = "IONOS Cloud Datacenter"
    description                   = "Creates an IONOS Cloud virtual datacenter in ${var.ionos_location} with groups mapped from meshStack project roles."
    info_link                     = "https://hub.meshcloud.io/platforms/ionos"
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
  metadata = {
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags.building_block
  }

  spec = {
    display_name              = coalesce(var.bbd_display_name, "IONOS Cloud Datacenter")
    symbol                    = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/ionos/datacenter/buildingblock/logo.png"
    description               = coalesce(var.bbd_description, "Creates an IONOS Cloud virtual datacenter with one group per meshStack project role, and IONOS Cloud users for the project's members.")
    support_url               = "https://docs.ionos.com/cloud"
    target_type               = "TENANT_LEVEL"
    run_transparency          = true
    supported_platforms       = coalesce(var.meshstack.supported_platforms, [{ kind = null, name = local.platform_type_ref.name, uuid = null }])
    use_in_landing_zones_only = true

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    This building block creates the IONOS Cloud virtual datacenter behind your meshStack project and
    gives everyone on your meshStack project access to it, with the role they hold there.

    ## 🎯 When to use it

    It runs automatically for every meshStack project created in the IONOS Cloud landing zone — you
    do not order it yourself. Manage access by adding or removing people on your meshStack project.

    ## 💡 Usage examples

    **Example 1: Start a new workload**
    You create a meshStack project in the IONOS Cloud landing zone. A datacenter named after your
    workspace and project appears in the Data Center Designer, where you build your servers,
    networks and storage.

    **Example 2: Give a colleague read access**
    You add a colleague as reader on your meshStack project. With the next run they can see the
    datacenter but not change it.

    ## 🔑 Signing in

    meshStack creates an IONOS Cloud user for you with your email address and a password nobody
    knows. On your first sign-in at the [Data Center Designer](https://dcd.ionos.com), choose
    **Forgot password** and set your own. Two-factor authentication may be required.

    Leaving the project removes your access to its datacenter. Your IONOS Cloud user stays, so you
    keep your password when you join another project.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Create the datacenter, its groups and shares | ✅ | ❌ |
    | Create IONOS Cloud users for project members | ✅ | ❌ |
    | Decide who is on the meshStack project, and with which role | ❌ | ✅ |
    | Set a password and second factor on first sign-in | ❌ | ✅ |
    | Build and run workloads inside the datacenter | ❌ | ✅ |
    EOT
    ))
  }

  version_spec = {
    draft         = var.hub.bbd_draft
    deletion_mode = "DELETE"
    runner_ref    = var.meshstack.runner_ref

    implementation = {
      terraform = {
        terraform_version              = "1.12.5"
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "modules/ionos/datacenter/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
        pre_run_script                 = <<-SH
          exec python3 ./prerun.py "$@"
        SH
      }
    }

    inputs = {
      location = {
        display_name    = "Location"
        description     = "IONOS Cloud location the datacenter is created in."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_location)
      }

      datacenter_name_prefix = {
        display_name    = "Datacenter Name Prefix"
        description     = "Prefix of the datacenter name, empty for none."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_datacenter_name_prefix)
      }

      service_group_ids = {
        display_name    = "Service Group IDs"
        description     = "IONOS Cloud groups the datacenter is also shared with, for the service building blocks."
        type            = "CODE"
        assignment_type = "STATIC"
        # jsonencode twice is correct, see https://registry.terraform.io/providers/meshcloud/meshstack/latest/docs/resources/building_block_definition#argument-1
        argument = jsonencode(jsonencode(var.ionos_service_group_ids))
      }

      workspace_identifier = {
        display_name    = "Workspace Identifier"
        description     = "Part of the datacenter name after the prefix."
        type            = "STRING"
        assignment_type = "WORKSPACE_IDENTIFIER"
      }

      project_identifier = {
        display_name    = "Project Identifier"
        description     = "Last part of the datacenter name."
        type            = "STRING"
        assignment_type = "PROJECT_IDENTIFIER"
      }

      users = {
        display_name    = "Users"
        description     = "Project users with role assignments from meshStack."
        type            = "CODE"
        assignment_type = "USER_PERMISSIONS"
      }

      IONOS_USER_FORCE_SEC_AUTH = {
        display_name    = "Require Two-Factor Authentication"
        description     = "Whether the pre-run script creates users that must set up a second factor."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(tostring(var.ionos_user_force_sec_auth))
      }

      # A password rather than an API token, which expires after a year at most.
      IONOS_USERNAME = {
        display_name    = "IONOS Username"
        description     = "Contract administrator the building block signs in as."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.ionos_username)
      }

      IONOS_PASSWORD = {
        display_name    = "IONOS Password"
        description     = "Password of the contract administrator."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = var.ionos_password
            secret_version = nonsensitive(sha256(var.ionos_password))
          }
        }
      }
    }

    outputs = {
      dcd_url = {
        display_name    = "Open Data Center Designer"
        type            = "STRING"
        assignment_type = "SIGN_IN_URL"
      }

      datacenter_id = {
        display_name    = "Datacenter ID"
        type            = "STRING"
        assignment_type = "PLATFORM_TENANT_ID"
      }

      datacenter_name = {
        display_name    = "Datacenter Name"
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
      version = ">= 0.29.3"
    }
  }
}
