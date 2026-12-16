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
  description = "Username of a contract administrator, which the building block signs in as. Its S3 key creates the buckets, and only an administrator's key may create a bucket every member can be granted. Two-factor authentication must be off for it, or the API rejects its password."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  description = "Password of `ionos_username`."
}

variable "ionos_region" {
  type        = string
  default     = "eu-central-4"
  description = "Contract-owned IONOS Object Storage region buckets are created in: `eu-central-4` (Frankfurt), `eu-central-3` (Berlin) or `us-central-1` (Lenexa)."
}

variable "ionos_platform_type" {
  type        = string
  default     = "IONOS"
  description = "Name of the custom meshStack platform type the IONOS Cloud platform is registered as, the default of `meshstack.supported_platforms`."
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

data "ionoscloud_user" "admin" {
  email = var.ionos_username
}

# One S3 key for all runs. A user can hold five, and IONOS creates them through the Cloud API with
# the password, so the administrator stays the only prerequisite. The provider of this file signs
# in as `ionos_username` as well.
resource "ionoscloud_s3_key" "admin" {
  user_id = data.ionoscloud_user.admin.id
}

# S3 accepts a new key only about 20 seconds after the Cloud API created it, and the definition's
# first run starts right away. Replacing the key waits again.
resource "time_sleep" "admin_key_propagation" {
  create_duration = "60s"

  triggers = {
    key_id = ionoscloud_s3_key.admin.id
  }
}

resource "meshstack_building_block_definition" "this" {
  depends_on = [time_sleep.admin_key_propagation]

  metadata = {
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags
  }

  spec = {
    display_name        = coalesce(var.bbd_display_name, "IONOS Cloud Object Storage Bucket")
    symbol              = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/ionos/storage-bucket/buildingblock/logo.png"
    description         = coalesce(var.bbd_description, "Creates an S3-compatible IONOS Object Storage bucket that your project's members can use with keys of their own.")
    support_url         = "https://docs.ionos.com/cloud/storage-and-backup/ionos-object-storage"
    target_type         = "TENANT_LEVEL"
    run_transparency    = true
    supported_platforms = coalesce(var.meshstack.supported_platforms, [{ kind = null, name = var.ionos_platform_type, uuid = null }])

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    This building block creates an S3-compatible IONOS Object Storage bucket in
    ${var.ionos_region}. Access follows your meshStack project: admins and users can read and write
    its objects, readers can read them. Nobody else can, except the contract's administrators.

    ## 🎯 When to use it

    Use this building block when you:
    - need object storage for files, backups or build artifacts next to your IONOS Cloud datacenter;
    - want access to it to follow who is on your meshStack project.

    ## 💡 Usage examples

    **Example 1: Storing user uploads**
    A web application on a server in your datacenter stores uploaded documents in the bucket. A
    member of the project generates an access key in the Data Center Designer and configures the
    application with it, the endpoint and the bucket name from the outputs.

    **Example 2: Sharing build artifacts**
    A CI pipeline writes artifacts with the key of a project user. Colleagues with the reader role
    download them with keys of their own, but cannot change them.

    ## 🔑 Access keys

    The building block hands out no credentials. Each member generates access keys of their own in
    the [Data Center Designer](https://dcd.ionos.com) under
    *Menu > Backup & Storage > Object Storage > Key management*. That needs the *Use Object Storage*
    privilege, which the project's admin and user groups have, but not its reader group. A key acts as its member, so removing someone from the project revokes their keys' access
    with the next run. The summary lists who has which access. A member who has no IONOS Cloud user
    yet gets access with the first run after the user exists.

    Bucket names are unique across all of IONOS Object Storage. Deleting the building block deletes
    the bucket with all its objects.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Create the bucket and grant access by meshStack project role | ✅ | ❌ |
    | Create IONOS Cloud users for project members | ✅ | ❌ |
    | Decide who is on the meshStack project, and with which role | ❌ | ✅ |
    | Generate, store and rotate your own access keys | ❌ | ✅ |
    | Manage the objects and their lifecycle | ❌ | ✅ |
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
        repository_path                = "modules/ionos/storage-bucket/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        use_mesh_http_backend_fallback = true
        enforce_lock_file              = true
        pre_run_script                 = <<-SH
          exec python3 ./prerun.py "$@"
        SH
      }
    }

    inputs = {
      bucket_name = {
        display_name                   = "Bucket Name"
        description                    = "Name of the bucket, unique across all IONOS Object Storage."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        value_validation_regex         = "^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$"
        validation_regex_error_message = "3-63 lowercase letters, digits and hyphens, starting and ending with a letter or digit."
        display_order                  = 1
      }


      region = {
        display_name    = "Region"
        description     = "Object Storage region the bucket is created in."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_region)
        display_order   = 2
      }

      admin_s3_access_key = {
        display_name    = "Admin S3 Access Key"
        description     = "S3 key of the contract administrator, which creates the bucket and its policy."
        type            = "STRING"
        assignment_type = "STATIC"
        display_order   = 3
        sensitive = {
          argument = {
            secret_value   = ionoscloud_s3_key.admin.id
            secret_version = sha256(ionoscloud_s3_key.admin.id)
          }
        }
      }

      admin_s3_secret_key = {
        display_name    = "Admin S3 Secret Key"
        description     = "Secret of the administrator's S3 key."
        type            = "STRING"
        assignment_type = "STATIC"
        display_order   = 4
        sensitive = {
          argument = {
            secret_value   = ionoscloud_s3_key.admin.secret_key
            secret_version = nonsensitive(sha256(ionoscloud_s3_key.admin.secret_key))
          }
        }
      }

      # A password rather than an API token, which expires after a year at most. The pre-run script
      # looks the members' users up with it, the provider the contract number.
      IONOS_USERNAME = {
        display_name    = "IONOS Username"
        description     = "Contract administrator the building block signs in as."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.ionos_username)
        display_order   = 5
      }

      IONOS_PASSWORD = {
        display_name    = "IONOS Password"
        description     = "Password of the contract administrator."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        display_order   = 6
        sensitive = {
          argument = {
            secret_value   = var.ionos_password
            secret_version = nonsensitive(sha256(var.ionos_password))
          }
        }
      }

      users = {
        display_name    = "Users"
        description     = "Project users with role assignments from meshStack, who get access to the bucket."
        type            = "CODE"
        assignment_type = "USER_PERMISSIONS"
        display_order   = 7
      }
    }

    outputs = {
      dcd_url = {
        display_name    = "Open Data Center Designer"
        type            = "STRING"
        assignment_type = "RESOURCE_URL"
      }

      bucket_name = {
        display_name    = "Bucket Name"
        type            = "STRING"
        assignment_type = "NONE"
      }

      region = {
        display_name    = "Region"
        type            = "STRING"
        assignment_type = "NONE"
      }

      endpoint = {
        display_name    = "Endpoint"
        type            = "STRING"
        assignment_type = "NONE"
      }

      bucket_url_path_style = {
        display_name    = "Path-Style URL"
        type            = "STRING"
        assignment_type = "NONE"
      }

      bucket_url_virtual_hosted_style = {
        display_name    = "Virtual-Hosted URL"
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
    ionoscloud = {
      source  = "ionos-cloud/ionoscloud"
      version = ">= 6.7.44, < 7"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.9.0, < 1.0.0"
    }
  }
}
