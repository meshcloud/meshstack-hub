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

variable "meshstack" {
  type = object({
    owning_workspace_identifier = string
    tags                        = optional(map(list(string)), {})
    runner_ref = optional(object({
      kind = string
      uuid = string
    }))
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
  `git_ref`: Hub release reference. Set to a tag (e.g. 'v1.2.3') or branch or commit sha of the meshstack-hub repo.
  `bbd_draft`: If true, the building block definition version is kept in draft mode.
  EOT
}

variable "approval_policies" {
  type = object({
    building_block_creation = optional(bool, false)
    user_input_changes      = optional(bool, false)
    any_input_changes       = optional(bool, false)
    manual_triggers         = optional(bool, false)
    version_upgrade         = optional(bool, false)
  })
  nullable = false
  default = {
    building_block_creation = false
    user_input_changes      = false
    any_input_changes       = false
    manual_triggers         = false
    version_upgrade         = false
  }
  description = "Run triggers that need an operator's approval before a run of this architecture is applied. The defaults are the provider's own, and the provider asserts them whenever the definition sets no policies — so a gate switched on in meshPanel is turned off again by the next apply unless it is set here."
}

variable "default_tags" {
  type = object({
    landingzone    = optional(map(list(string)), {})
    building_block = optional(map(list(string)), {})
  })
  nullable = false

  # Spelled out rather than left to the `optional()` defaults: this feeds an input's `json_schema`
  # default, and a consumer that does not evaluate object-attribute defaulting would see unset
  # fields. See .agents/references/meshstack-integration.md.
  default = {
    landingzone = {
      LandingZoneFamily = ["sandbox"]
      confidentiality   = ["internal", "public"]
      environment       = ["dev"]
    }
    building_block = {}
  }

  description = "Starter values pre-filling the Tags form, as maps of tag key to values. Ships with an example set; override per foundation to match the instance's own tag schema. The operator can still edit, extend or clear them when ordering."
}

output "building_block_definition" {
  description = "BBD is consumed in building block compositions."
  value = {
    uuid        = meshstack_building_block_definition.this.metadata.uuid
    version_ref = var.hub.bbd_draft ? meshstack_building_block_definition.this.version_latest : meshstack_building_block_definition.this.version_latest_release
  }
}

# The Tags input is a meshPanel form: a map of free-form keys has no form widget, so each map is a
# growable array of {key, values} entries, which buildingblock/ folds back into a map.
locals {
  # Must match local.services in buildingblock/main.tf, which maps them back to its modules.
  service_labels = [
    "Server: VM with SSH access",
    "Storage Bucket: S3 object storage for the project's members",
    "PostgreSQL: managed database in the datacenter's network",
    "Kubernetes: managed cluster with a node pool in the datacenter",
    "Container Registry: private image registry",
  ]

  tag_list_schema = {
    type = "array"
    items = {
      type     = "object"
      required = ["key", "values"]
      properties = {
        key    = { type = "string", title = "Tag Key" }
        values = { type = "array", title = "Values", minItems = 1, items = { type = "string" } }
      }
    }
  }

  tags_default_entries = {
    for section, m in {
      landingzone    = var.default_tags.landingzone
      building_block = var.default_tags.building_block
    } : section => [for tk, tv in m : { key = tk, values = tv }]
  }

  tags_json_schema = {
    "$schema" = "http://json-schema.org/draft-07/schema#"
    type      = "object"
    # Nothing is required. meshPanel counts an empty array as a missing required value, and does so
    # silently: the order button stays disabled with no field marked.
    required = []
    properties = {
      landingzone    = merge(local.tag_list_schema, { title = "Landing Zone Tags", default = local.tags_default_entries.landingzone })
      building_block = merge(local.tag_list_schema, { title = "Building Block Tags", default = local.tags_default_entries.building_block })
    }
  }
}

resource "meshstack_building_block_definition" "this" {
  metadata = {
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags
  }

  spec = {
    display_name      = coalesce(var.bbd_display_name, "IONOS Cloud Landing Zone Reference Architecture")
    symbol            = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/reference-architectures/ionos-landingzone/buildingblock/logo.png"
    description       = coalesce(var.bbd_description, "Onboards an IONOS Cloud contract into meshStack: the IONOS Cloud Datacenter platform with its landing zone, which gives every project a virtual datacenter and its members IONOS Cloud users.")
    support_url       = "https://docs.ionos.com/cloud"
    target_type       = "WORKSPACE_LEVEL"
    run_transparency  = true
    approval_policies = var.approval_policies

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    The **IONOS Cloud Landing Zone** building block onboards an IONOS Cloud contract into meshStack in
    one run. It registers the **IONOS Cloud Datacenter** platform, its default landing zone and the
    datacenter building block definition, which signs in as the contract administrator you provide.

    ## 🎯 When to use it

    Use this building block when you:
    - want application teams to get IONOS Cloud virtual datacenters self-service, with access that
      follows meshStack project roles.
    - run several meshStack instances against one IONOS Cloud contract and want to tell their
      datacenters apart by a name prefix.

    ## 💡 Usage examples

    **Example 1: A datacenter for every team**
    A platform engineer runs this building block once with the contract administrator's
    credentials. Teams then create meshStack projects in the IONOS Cloud landing zone, and each gets a
    virtual datacenter with one group per project role.

    **Example 2: Two meshStacks, one contract**
    The demo and the production meshStack each run this building block with their own
    **Datacenter Name Prefix**, such as `demo` and `prod`. Every datacenter in the contract shows
    which meshStack it belongs to.

    ## 📦 Resources created

    - **meshStack location** – named after the platform identifier, unless the global one is used.
    - **IONOS Cloud Datacenter platform** – the platform type, `IONOS` unless you name another one,
      the platform and its default landing zone.
    - **IONOS Cloud Datacenter building block definition** – the landing zone's mandatory building
      block. Per project it creates a virtual datacenter, one group per meshStack role with a share on
      the datacenter, and an IONOS Cloud user for every member who has none yet.
    - **Service building block definitions** – the ones you pick under **Services**, which teams add
      to their datacenter: Server, Storage Bucket, PostgreSQL, Kubernetes and Container Registry. Storage
      Bucket signs in as the administrator, the others as a service user this building block creates,
      who is no administrator and reaches only this landing zone's datacenters.

    ## 🔑 Authentication

    You provide the username and password of a contract administrator, with two-factor
    authentication off. This run checks them, and the datacenter building blocks sign in with them on
    every run. A password does not expire, unlike an API token. When it changes, update the
    **Password** input and run this building block again.

    ## 📊 Shared responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Provide the contract administrator and keep its password current | ✅ | ❌ |
    | Provision the location and IONOS Cloud Datacenter platform | ✅ | ❌ |
    | Request datacenters through the landing zone | ❌ | ✅ |
    | Decide who is on each project, and with which role | ❌ | ✅ |
    | Manage servers, networks and storage inside the datacenter | ❌ | ✅ |
    EOT
    ))
  }

  version_spec = {
    draft         = var.hub.bbd_draft
    runner_ref    = var.meshstack.runner_ref
    deletion_mode = "DELETE"

    permissions = [
      "INTEGRATION_LIST",
      "BUILDINGBLOCKDEFINITION_LIST",
      "BUILDINGBLOCKDEFINITION_SAVE",
      "BUILDINGBLOCKDEFINITION_DELETE",
      "BUILDINGBLOCKRUNNER_LIST",
      "LANDINGZONE_LIST",
      "LANDINGZONE_SAVE",
      "LANDINGZONE_DELETE",
      "PLATFORMINSTANCE_LIST",
      "PLATFORMINSTANCE_SAVE",
      "PLATFORMINSTANCE_DELETE"
    ]

    implementation = {
      terraform = {
        terraform_version              = "1.12.5"
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "reference-architectures/ionos-landingzone/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = {
      platform_identifier = {
        display_name                   = "Platform Identifier"
        description                    = "Identifier for the IONOS Cloud platform created in meshStack (up to 30 lowercase letters, digits and dashes)."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        value_validation_regex         = "^[a-z0-9-]{1,30}$"
        validation_regex_error_message = "platform_identifier must be 1-30 lowercase letters, digits, or dashes."
        display_order                  = 10
      }

      platform_type = {
        display_name                   = "Platform Type"
        description                    = "Name of the meshStack platform type the platform is registered as. It is unique across the meshStack instance: a second IONOS Cloud landing zone in the same instance needs another one, or reuses this one."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        default_value                  = jsonencode("IONOS")
        value_validation_regex         = "^[A-Z0-9-]{1,30}$"
        validation_regex_error_message = "platform_type must be 1-30 uppercase letters, digits, or dashes."
        display_order                  = 15
      }

      platform_type_create = {
        display_name    = "Create Platform Type"
        description     = "Create the platform type. Turn it off to reuse one that already exists in the meshStack instance."
        type            = "BOOLEAN"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode(true)
        display_order   = 17
      }

      ionos_username = {
        display_name           = "Administrator Username"
        description            = "Username of an administrator of the IONOS Cloud contract, with two-factor authentication off."
        type                   = "STRING"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        display_order          = 20
      }

      ionos_password = {
        display_name           = "Password"
        description            = "Password of the administrator. The datacenter building blocks sign in with it on every run."
        type                   = "STRING"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        sensitive              = {}
        display_order          = 30
      }

      ionos_location = {
        display_name      = "Location"
        description       = "IONOS Cloud location datacenters are created in."
        type              = "SINGLE_SELECT"
        assignment_type   = "USER_INPUT"
        selectable_values = ["de/fra", "de/fra/2", "de/txl", "es/vit", "fr/par", "gb/bhx", "gb/lhr", "us/ewr", "us/las", "us/mci"]
        default_value     = jsonencode("de/fra")
        display_order     = 40
      }

      datacenter_name_prefix = {
        display_name                   = "Datacenter Name Prefix"
        description                    = "Prefix of every datacenter name, which is `<prefix>-<workspace>-<project>`. Tells apart the datacenters of several meshStack instances in one contract. Leave empty for none."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        is_optional                    = true
        value_validation_regex         = "^[a-z0-9-]{0,20}$"
        validation_regex_error_message = "datacenter_name_prefix must be up to 20 lowercase letters, digits, or dashes."
        display_order                  = 50
      }

      ionos_user_force_sec_auth = {
        display_name           = "Require Two-Factor Authentication"
        description            = "Whether the IONOS Cloud users the datacenter building blocks create must set up a second factor."
        type                   = "BOOLEAN"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        default_value          = jsonencode(true)
        display_order          = 60
      }

      # meshPanel shows the selectable values as they are, so each one names what it provisions.
      services = {
        display_name           = "Services"
        description            = "Building block definitions this landing zone offers to application teams for their datacenters. Deselecting one deletes its definition."
        type                   = "MULTI_SELECT"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        selectable_values      = local.service_labels
        default_value          = jsonencode(local.service_labels)
        display_order          = 65
      }

      tags = {
        display_name           = "Tags"
        description            = "Tags forwarded to the landing zone and the datacenter building block definition. Build them in the form: add {key, values} entries."
        type                   = "JSON"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        display_order          = 70
        json_schema            = jsonencode(local.tags_json_schema)
      }

      use_global_location = {
        display_name    = "Use Global Location"
        description     = "If true, use the existing global meshStack location instead of creating a dedicated location for this platform."
        type            = "BOOLEAN"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode(false)
        display_order   = 80
      }

      runner_ref = {
        display_name    = "Runner"
        description     = "Runner to use for the definition created by this building block. Set to `{}` to use the default shared runner."
        type            = "CODE"
        assignment_type = "STATIC"
        argument        = jsonencode(jsonencode(coalesce(var.meshstack.runner_ref, {})))
        display_order   = 85
      }

      workspace = {
        display_name    = "Workspace Identifier"
        description     = "Workspace that will own the created platform, location and landing zone."
        type            = "STRING"
        assignment_type = "WORKSPACE_IDENTIFIER"
        display_order   = 90
      }

      hub = {
        display_name    = "Hub"
        description     = "HCL object with `git_ref` (meshstack-hub reference used to source the nested integration) and `bbd_draft` (forwarded to its building block definition draft state)."
        type            = "CODE"
        assignment_type = "STATIC"
        argument        = jsonencode(jsonencode(var.hub))
        display_order   = 100
      }
    }

    outputs = {
      platform_identifier = {
        display_name    = "Platform Identifier"
        type            = "STRING"
        assignment_type = "NONE"
      }

      dcd_url = {
        display_name    = "Open Data Center Designer"
        type            = "STRING"
        assignment_type = "RESOURCE_URL"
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
