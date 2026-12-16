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

variable "ovh_endpoint" {
  type        = string
  default     = "ovh-eu"
  description = "OVHcloud API endpoint the building block calls, e.g. `ovh-eu`, `ovh-ca` or `ovh-us`."
}

variable "ovh_region" {
  type        = string
  default     = "GRA"
  description = "OVHcloud Object Storage region buckets are created in, upper case, e.g. `GRA` or `EU-WEST-PAR`."
}

variable "ovh_application_key" {
  type        = string
  nullable    = false
  description = "Application key of the OVHcloud API application the building block authenticates as."
}

# The same classic API credential as the OVHcloud Project building block's; see its README for why
# and how to restrict the consumer key.
variable "ovh_application_secret" {
  type        = string
  nullable    = false
  ephemeral   = true
  description = "Application secret of the OVHcloud API application."
}

variable "ovh_consumer_key" {
  type        = string
  nullable    = false
  ephemeral   = true
  description = "Consumer key the building block authenticates with."
}

variable "ovh_credentials_version" {
  type        = string
  nullable    = false
  default     = "1"
  description = "Increase to send a changed `ovh_application_secret` and `ovh_consumer_key` to meshStack."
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
    })), [{ name = "OVH" }])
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
    display_name        = coalesce(var.bbd_display_name, "OVHcloud Object Storage Bucket")
    symbol              = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/ovh/storage-bucket/buildingblock/logo.png"
    description         = coalesce(var.bbd_description, "Creates an encrypted S3 Object Storage bucket in your OVHcloud project, owned by a user that may access only that bucket.")
    support_url         = "https://www.ovh.com/manager/#/public-cloud"
    target_type         = "TENANT_LEVEL"
    run_transparency    = true
    supported_platforms = var.meshstack.supported_platforms

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    This building block creates an encrypted S3 Object Storage bucket in your OVHcloud Public Cloud
    project, owned by a Public Cloud user that may access this bucket only. You get that user's S3
    credentials in the OVHcloud Control Panel, and your application talks to the bucket through
    the S3 endpoint with any S3 client.

    ## 🎯 When to use it

    Use this building block when you:
    - need object storage for files, backups or build artifacts;
    - want credentials for one application that cannot reach any other bucket.

    ## 💡 Usage examples

    **Example 1: Storing user uploads**
    A web application stores uploaded documents in the bucket. It uses the endpoint from the building
    block outputs and the user's S3 credentials, with any S3 client library.

    **Example 2: Backups with history**
    A nightly job writes database dumps to the bucket. With versioning on, an overwritten or deleted
    dump can still be restored.

    ## 📝 Good to know

    - Leave the bucket name empty to get one derived from your project and a random suffix.
    - OVHcloud creates S3 credentials for the user, but they never appear in meshStack. Open *S3
      Credentials* and find the user named in the summary. The access key is in the table, and the
      secret key is under *View the secret key* in the user's menu. Its policy allows this bucket
      only.
    - Anyone with access to the project in the OVHcloud Control Panel can read the secret key.
    - Empty the bucket, old versions included, before you delete the building block. Otherwise the
      deletion fails right away and names the number of objects left; delete the building block
      again once the bucket is empty. Deleting the building block deletes the user and its S3
      credentials too.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Create the bucket and the user scoped to it | ✅ | ❌ |
    | Keep the bucket encrypted | ✅ | ❌ |
    | Store the S3 credentials safely in the application | ❌ | ✅ |
    | Manage the objects, their lifecycle and their costs | ❌ | ✅ |
    | Empty the bucket before deleting the building block | ❌ | ✅ |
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
        enforce_lock_file              = true
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "modules/ovh/storage-bucket/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        use_mesh_http_backend_fallback = true
        pre_run_script                 = file("${path.module}/buildingblock/prerun.sh")
      }
    }

    inputs = {
      bucket_name = {
        display_name                   = "Bucket Name"
        description                    = "Leave empty to derive a name from the project."
        display_order                  = 1
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        is_optional                    = true
        value_validation_regex         = "^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$"
        validation_regex_error_message = "3-63 lowercase letters, digits and hyphens, starting and ending with a letter or digit."
      }

      enable_versioning = {
        display_name           = "Keep Object Versions"
        description            = "Keep previous versions of overwritten and deleted objects."
        display_order          = 2
        type                   = "BOOLEAN"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(true)
        updateable_by_consumer = true
      }

      region = {
        display_name    = "Region"
        description     = "OVHcloud Object Storage region the bucket is created in."
        display_order   = 3
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ovh_region)
      }

      endpoint = {
        display_name    = "Endpoint"
        description     = "OVHcloud API endpoint."
        display_order   = 4
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ovh_endpoint)
      }

      OVH_APPLICATION_KEY = {
        display_name    = "OVHcloud Application Key"
        description     = "Application key of the OVHcloud API application the building block authenticates as."
        display_order   = 5
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.ovh_application_key)
      }

      OVH_APPLICATION_SECRET = {
        display_name    = "OVHcloud Application Secret"
        description     = "Application secret of the OVHcloud API application."
        display_order   = 6
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = var.ovh_application_secret
            secret_version = var.ovh_credentials_version
          }
        }
      }

      OVH_CONSUMER_KEY = {
        display_name    = "OVHcloud Consumer Key"
        description     = "Consumer key the building block authenticates with."
        display_order   = 7
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = var.ovh_consumer_key
            secret_version = var.ovh_credentials_version
          }
        }
      }

      project_id = {
        display_name    = "Project ID"
        description     = "OVHcloud Public Cloud project the bucket is created in."
        display_order   = 8
        type            = "STRING"
        assignment_type = "PLATFORM_TENANT_ID"
      }
    }

    outputs = {
      bucket_name = {
        display_name    = "Bucket Name"
        type            = "STRING"
        assignment_type = "NONE"
      }

      s3_endpoint = {
        display_name    = "S3 Endpoint"
        type            = "STRING"
        assignment_type = "NONE"
      }

      s3_user = {
        display_name    = "S3 User"
        type            = "STRING"
        assignment_type = "NONE"
      }

      users_url = {
        display_name    = "S3 Credentials"
        type            = "STRING"
        assignment_type = "SIGN_IN_URL"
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
      version = ">= 0.29.3, < 0.30" # enforce_lock_file
    }
  }
}
