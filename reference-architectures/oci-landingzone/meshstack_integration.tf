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
      LandingZoneFamily = ["cloud-native"]
      confidentiality   = ["internal"]
    }
    building_block = {}
  }

  description = "Starter values pre-filling the Tags form, as maps of tag key to values. Ships with an example set; override per foundation to match the instance's own tag schema. The operator can still edit, extend or clear them when ordering."
}

output "building_block_definition" {
  description = "BBD is consumed in building block compositions."
  value = {
    uuid        = meshstack_building_block_definition.this.metadata.uuid
    version_ref = meshstack_building_block_definition.this.version_latest
  }
}

# The Tags input is a meshPanel form: a map of free-form keys has no form widget, so each map is a
# growable array of {key, values} entries, which buildingblock/ folds back into a map.
locals {
  environments = ["dev", "qa", "test", "prod"]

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
    display_name      = coalesce(var.bbd_display_name, "OCI Landing Zone Reference Architecture")
    symbol            = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/reference-architectures/oci-landingzone/buildingblock/logo.png"
    description       = coalesce(var.bbd_description, "Onboards an Oracle Cloud Infrastructure tenancy into meshStack: the OCI Compartment platform with a Cloud-Native and a Sandbox landing zone, which give every project a compartment with access for its members.")
    support_url       = "https://docs.oracle.com/iaas/Content/home.htm"
    target_type       = "WORKSPACE_LEVEL"
    run_transparency  = true
    approval_policies = var.approval_policies

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    The **OCI Landing Zone** building block onboards an Oracle Cloud Infrastructure tenancy into
    meshStack in one run. It lays out a compartment per landing zone, registers the **OCI
    Compartment** platform with a Cloud-Native and a Sandbox landing zone, and the compartment
    building block definition, which signs in as a backplane user this run creates.

    ## 🎯 When to use it

    Use this building block when you:
    - want application teams to get OCI compartments self-service, with access that follows
      meshStack project roles.
    - want production workloads separated by environment, and a sandbox for everything else.

    ## 💡 Usage examples

    **Example 1: Compartments for every team**
    A platform engineer runs this building block once with the API key of a tenancy administrator.
    Teams then create meshStack projects in the Cloud-Native landing zone, and each gets a
    compartment below the compartment of its environment tag, with one IAM group per project role.

    **Example 2: A playground next to production**
    A team that wants to try something creates its project in the Sandbox landing zone. Its
    compartment lands in the sandbox compartment, whatever its environment tag says.

    ## 📦 Resources created

    - **Compartments** – `<platform>-cloud-native` with one compartment per environment, and
      `<platform>-sandbox`, below the root compartment you name.
    - **Backplane** – an OCI user with an API key, in a group whose policy only manages
      compartments and policies below these compartments, and groups.
    - **meshStack location** – named after the platform identifier, unless the global one is used.
    - **OCI Compartment platform** – the platform type, `OCI` unless you name another one, the
      platform and its two landing zones.
    - **OCI Compartment building block definition** – the landing zones' mandatory building block.
      Per project it creates a compartment, one IAM group per meshStack role and a policy granting
      each group access.
    - **Audit log retention** – only when you set it. It applies to the whole tenancy.
    - **Identity provider** – only when you give a SAML metadata URL. It federates your company
      identity provider into the tenancy's default identity domain and creates each user on their
      first sign-in.

    ## 🔑 Authentication

    You provide the API key of an OCI user who may create compartments below the root compartment
    and users, groups and policies at the tenancy root, such as a member of `Administrators`. This
    run uses it, and nothing else does: the compartment building blocks sign in as the backplane
    user. Project members are matched to OCI users by email, so give the SAML metadata URL of your
    identity provider, or set up single sign-on for the tenancy yourself.

    ## 📊 Shared responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Provide the administrator API key and single sign-on | ✅ | ❌ |
    | Provision the compartment layout, location and OCI Compartment platform | ✅ | ❌ |
    | Request compartments through the landing zones | ❌ | ✅ |
    | Decide who is on each project, and with which role | ❌ | ✅ |
    | Manage resources inside the compartment | ❌ | ✅ |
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
        terraform_version              = "~> 1.12"
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "reference-architectures/oci-landingzone/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = {
      platform_identifier = {
        display_name                   = "Platform Identifier"
        description                    = "Identifier for the OCI platform created in meshStack (up to 30 lowercase letters, digits and dashes). It also prefixes the compartments."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        value_validation_regex         = "^[a-z0-9-]{1,30}$"
        validation_regex_error_message = "platform_identifier must be 1-30 lowercase letters, digits, or dashes."
        display_order                  = 10
      }

      platform_type = {
        display_name                   = "Platform Type"
        description                    = "Name of the meshStack platform type the platform is registered as. It is unique across the meshStack instance: a second OCI landing zone in the same instance needs another one, or reuses this one."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        default_value                  = jsonencode("OCI")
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

      oci_tenancy_ocid = {
        display_name                   = "Tenancy OCID"
        description                    = "OCID of the OCI tenancy."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        value_validation_regex         = "^ocid1\\.tenancy\\.[a-z0-9]+\\.\\.[a-z0-9]+$"
        validation_regex_error_message = "oci_tenancy_ocid must be a tenancy OCID."
        display_order                  = 20
      }

      oci_region = {
        display_name    = "Home Region"
        description     = "Home region of the tenancy, where IAM changes are made."
        type            = "STRING"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode("eu-frankfurt-1")
        display_order   = 25
      }

      oci_user_ocid = {
        display_name           = "Administrator User OCID"
        description            = "OCID of the OCI user this run signs in as, such as a member of Administrators."
        type                   = "STRING"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        display_order          = 30
      }

      oci_fingerprint = {
        display_name           = "API Key Fingerprint"
        description            = "Fingerprint of the administrator's API key."
        type                   = "STRING"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        display_order          = 32
      }

      oci_private_key = {
        display_name           = "API Private Key"
        description            = "PEM private key of the administrator's API key. Only this run uses it."
        type                   = "STRING"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        sensitive              = {}
        display_order          = 34
      }

      root_compartment_id = {
        display_name    = "Root Compartment OCID"
        description     = "Compartment the landing zone compartments are created in. The tenancy OCID for its root compartment."
        type            = "STRING"
        assignment_type = "USER_INPUT"
        display_order   = 40
      }

      backplane_email = {
        display_name    = "Backplane User Email"
        description     = "Email of the OCI user the compartment building blocks sign in as. Mail to it should reach the platform team."
        type            = "STRING"
        assignment_type = "USER_INPUT"
        display_order   = 45
      }

      environments = {
        display_name           = "Cloud-Native Environments"
        description            = "Environments of the Cloud-Native landing zone, each with its own compartment."
        type                   = "MULTI_SELECT"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        selectable_values      = local.environments
        default_value          = jsonencode(["dev", "prod"])
        display_order          = 50
      }

      environment_tag_key = {
        display_name    = "Environment Tag"
        description     = "Key of the meshStack project tag whose first value picks the Cloud-Native environment."
        type            = "STRING"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode("environment")
        display_order   = 55
      }

      audit_retention_days = {
        display_name    = "Audit Log Retention (Days)"
        description     = "Days OCI keeps the audit log of the whole tenancy, 90 to 365. Leave empty to keep the tenancy's setting."
        type            = "INTEGER"
        assignment_type = "USER_INPUT"
        is_optional     = true
        display_order   = 60
      }

      identity_provider = {
        display_name           = "Identity Provider"
        description            = "Company SAML identity provider project users sign in through, such as an enterprise application of Microsoft Entra ID. Leave it empty to skip federation. The tenancy takes one identity provider per issuer, so remove one you set up by hand first."
        type                   = "JSON"
        assignment_type        = "USER_INPUT"
        updateable_by_consumer = true
        is_optional            = true
        display_order          = 65

        # No defaults: meshPanel submits a form with defaults as a value, so an untouched form would
        # switch federation on. The metadata URL is what does.
        json_schema = jsonencode({
          "$schema" = "http://json-schema.org/draft-07/schema#"
          type      = "object"
          properties = {
            name              = { type = "string", title = "Name (default: company-idp)" }
            saml_metadata_url = { type = "string", title = "SAML Metadata URL" }
          }
        })
      }

      tags = {
        display_name           = "Tags"
        description            = "Tags forwarded to the landing zones and the compartment building block definition. Build them in the form: add {key, values} entries."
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
        description     = "Workspace that will own the created platform, location and landing zones."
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

      console_url = {
        display_name    = "Open in OCI Console"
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
      version = ">= 0.29.3, < 0.30"
    }
  }
}
