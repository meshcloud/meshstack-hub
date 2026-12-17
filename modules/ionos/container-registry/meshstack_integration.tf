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
  description = "Username of the IONOS Cloud user the building block signs in as, with the privilege to manage container registries, for example a contract administrator. Two-factor authentication must be off for it, or the API rejects its password."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  description = "Password of `ionos_username`."
}

variable "ionos_location" {
  type        = string
  default     = "de/fra"
  description = "IONOS Cloud location registries are created in. The container registry offers only `de/fra`."
}

variable "ionos_platform_type" {
  type        = string
  default     = "IONOS"
  description = "Name of the custom meshStack platform type the IONOS Cloud platform is registered as, the default supported platform."
}

variable "meshstack" {
  type = object({
    owning_workspace_identifier = string
    tags                        = optional(map(list(string)), {})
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

resource "meshstack_building_block_definition" "this" {
  metadata = {
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags
  }

  spec = {
    display_name        = coalesce(var.bbd_display_name, "IONOS Cloud Container Registry")
    symbol              = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/ionos/container-registry/buildingblock/logo.png"
    description         = coalesce(var.bbd_description, "Provisions an IONOS Cloud container registry with a token that can push and pull images.")
    support_url         = "https://docs.ionos.com/cloud/containers/container-registry"
    target_type         = "TENANT_LEVEL"
    run_transparency    = true
    supported_platforms = coalesce(var.meshstack.supported_platforms, [{ kind = null, name = var.ionos_platform_type, uuid = null }])

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
      Provisions a managed IONOS Cloud container registry for your team, with a token your
      pipelines and workloads use to push and pull images.

      ## 🎯 When to use it

      Use this building block when you:
      - build container images in CI and need somewhere to push them
      - run workloads on IONOS Cloud, for example on Managed Kubernetes, that pull private images

      ## 💡 Usage examples

      **Example 1: Push from CI**
      Your pipeline signs in with the building block's `docker login` command and the token
      password, then pushes `<registry host>/my-app:1.0`.

      **Example 2: Pull into Kubernetes**
      You create an image pull secret from the registry host, token username and token password,
      and reference it in your deployments.

      ## 📦 Resources created

      - **Registry** – reachable at `<registry name>.cr.de-fra.ionos.com`. The name is the host
        name, so it must be unique across IONOS Cloud.
      - **Token** – one token named `meshstack` that may push and pull every repository and never
        expires. Its password is a building block output, which everyone with access to this
        building block can read.

      ## 📊 Shared Responsibility

      | Responsibility | Platform Team | Application Team |
      |---|:---:|:---:|
      | Provide the IONOS Cloud contract the registry runs in | ✅ | ❌ |
      | Create the registry and its token | ✅ | ❌ |
      | Choose a registry name nobody uses yet | ❌ | ✅ |
      | Keep the token password secret, and rotate it when it leaks | ❌ | ✅ |
      | Push, tag and clean up images | ❌ | ✅ |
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
        repository_path                = "modules/ionos/container-registry/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = {
      registry_name = {
        display_name                   = "Registry Name"
        description                    = "Name of the registry and first label of its host name, unique across IONOS Cloud."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        display_order                  = 1
        value_validation_regex         = "^[a-z][-a-z0-9]{1,61}[a-z0-9]$"
        validation_regex_error_message = "Registry name must be 3 to 63 characters of lowercase letters, digits and dashes, start with a letter and not end with a dash."
      }

      vulnerability_scanning = {
        display_name           = "Vulnerability Scanning"
        description            = "Scan pushed images for vulnerabilities, which IONOS Cloud charges extra for."
        type                   = "BOOLEAN"
        assignment_type        = "USER_INPUT"
        display_order          = 2
        default_value          = jsonencode(false)
        updateable_by_consumer = true
      }

      location = {
        display_name    = "Location"
        description     = "IONOS Cloud location of the registry."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_location)
      }

      # A password rather than an API token, which expires after a year at most.
      IONOS_USERNAME = {
        display_name    = "IONOS Username"
        description     = "IONOS Cloud user the building block signs in as."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.ionos_username)
      }

      IONOS_PASSWORD = {
        display_name    = "IONOS Password"
        description     = "Password of the IONOS Cloud user."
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
      registry_name = {
        display_name    = "Registry Name"
        type            = "STRING"
        assignment_type = "NONE"
      }

      registry_host = {
        display_name    = "Registry Host"
        type            = "STRING"
        assignment_type = "NONE"
      }

      token_username = {
        display_name    = "Token Username"
        type            = "STRING"
        assignment_type = "NONE"
      }

      # An output, as there is no IONOS Cloud secrets manager building block to hand it over through.
      token_password = {
        display_name    = "Token Password"
        type            = "STRING"
        assignment_type = "NONE"
        sensitive       = {}
      }

      docker_login = {
        display_name    = "Docker Login"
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
      version = ">= 0.29.1, < 0.30"
    }
  }
}
