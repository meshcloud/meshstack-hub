variable "gcp_project_id" {
  type        = string
  description = "GCP project ID where the storage bucket will be created."
}

variable "workload_identity" {
  type = object({
    pool_identifier = optional(string, "meshstack-building-block-pool")
  })
  default     = {}
  description = "Workload identity federation settings for GCP authentication. GCP soft-deletes a workload identity pool for ~30 days and refuses to reissue its id in that window, so a backplane that has to be recreated needs a fresh pool_identifier."
}

variable "backplane_service_account_id" {
  type        = string
  default     = "buildingblock-storage-sa"
  description = "Account id of the backplane service account. Service accounts are scoped to their project, so a project hosting more than one deployment of this backplane needs a distinct id per deployment."
}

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
    additional_trusted_runner_refs = optional(list(object({
      kind = string
      uuid = string
    })), [])
    original_runner_ref = optional(object({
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

# Lookup specified runner for workload identity federation info. Null results in the default hosted runner.
module "runner" {
  source = "github.com/meshcloud/meshstack-hub//modules/meshstack/runner-identity?ref=${var.hub.git_ref}"

  cloud                          = "gcp"
  runner_ref                     = var.meshstack.runner_ref
  additional_trusted_runner_refs = var.meshstack.additional_trusted_runner_refs
  versions                       = meshstack_building_block_definition.gcp_storage_bucket.versions
}

output "building_block_definition" {
  description = "BBD is consumed in building block compositions."
  value = {
    uuid        = meshstack_building_block_definition.gcp_storage_bucket.metadata.uuid
    version_ref = var.hub.bbd_draft ? meshstack_building_block_definition.gcp_storage_bucket.version_latest : meshstack_building_block_definition.gcp_storage_bucket.version_latest_release
  }
}

module "backplane" {
  source = "github.com/meshcloud/meshstack-hub//modules/gcp/storage-bucket/backplane?ref=${var.hub.git_ref}"

  project_id         = var.gcp_project_id
  service_account_id = var.backplane_service_account_id

  workload_identity_federation = {
    workload_identity_pool_identifier = var.workload_identity.pool_identifier
    subject_token_file_path           = module.runner.token_path
    runner_uuid                       = module.runner.ref.uuid
    original_runner_uuid              = var.meshstack.original_runner_ref == null ? null : lookup(module.runner.entry_runner_uuids, var.meshstack.original_runner_ref.uuid, var.meshstack.original_runner_ref.uuid)
  }

  workload_identity_federation_trust = {
    issuer   = module.runner.issuer
    audience = module.runner.audience
    subjects = [meshstack_building_block_definition.gcp_storage_bucket.version_latest.workload_identity_federation.subject]
  }

  trusted_runner_identities = module.runner.trusted_identities
}

resource "meshstack_building_block_definition" "gcp_storage_bucket" {
  metadata = {
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags
  }

  spec = {
    display_name = coalesce(var.bbd_display_name, "GCP Storage Bucket")
    description  = coalesce(var.bbd_description, "Provides a GCP Cloud Storage bucket for object storage.")
    readme = coalesce(var.bbd_readme, chomp(<<-EOT
      This building block provisions a **GCP Cloud Storage bucket** in your GCP project, providing
      scalable and durable object storage for application data, static assets, and backups.

      ## 🎯 When to use it

      Use this building block when your application team needs:
      - A dedicated GCS bucket to store files, blobs, or build artifacts.
      - Object storage provisioned per workspace without managing GCP infrastructure directly.

      ## 💡 Usage examples

      **Example 1: Storing build artifacts**
      A CI/CD pipeline uploads compiled artifacts to a per-workspace GCS bucket, keeping
      build outputs isolated and accessible only to the owning team.

      **Example 2: Static website assets**
      A frontend team stores images and compiled assets in a GCS bucket and configures
      their CDN or application to serve them from there.

      ## 📊 Shared Responsibility

      | Responsibility | Platform Team | Application Team |
      |---|:---:|:---:|
      | Provision and manage the GCS bucket | ✅ | ❌ |
      | Configure service account credentials | ✅ | ❌ |
      | Choose bucket name, region, and labels | ❌ | ✅ |
      | Manage objects and lifecycle policies | ❌ | ✅ |
      | Control access to bucket contents | ❌ | ✅ |
      EOT
    ))
    support_url       = ""
    documentation_url = ""
    target_type       = "WORKSPACE_LEVEL"
  }

  version_spec = {
    draft         = var.hub.bbd_draft
    deletion_mode = "DELETE"
    runner_ref    = module.runner.ref

    implementation = {
      terraform = {
        terraform_version              = "~> 1.12"
        enforce_lock_file              = true
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "modules/gcp/storage-bucket/buildingblock"
        ref_name                       = var.hub.git_ref
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = {
      GOOGLE_APPLICATION_CREDENTIALS = {
        type            = "STRING"
        assignment_type = "STATIC"
        display_name    = "Google Application Credentials"
        description     = "The path to the Google application credentials JSON file for authentication."
        is_environment  = true
        argument        = jsonencode("./CREDENTIALS_FILE")
      }
      CREDENTIALS_FILE = {
        type            = "FILE"
        assignment_type = "STATIC"
        display_name    = "Credentials File"
        description     = "The credentials file containing the Google application credentials JSON content. This input is used to securely pass the credentials content to the building block."

        sensitive = {
          argument = {
            secret_value   = "data:application/json;base64,${base64encode(module.backplane.credentials_json)}"
            secret_version = nonsensitive(sha256("data:application/json;base64,${base64encode(module.backplane.credentials_json)}"))
          }
        }
      }
      project_id = {
        type            = "STRING"
        assignment_type = "STATIC"
        display_name    = "GCP Project ID"
        description     = "The ID of the GCP project where the storage bucket will be created."
        argument        = jsonencode(var.gcp_project_id)
      }
      location = {
        type            = "STRING"
        assignment_type = "USER_INPUT"
        display_name    = "Bucket Location"
        description     = "The location/region where the GCP storage bucket will be created."
        default_value   = jsonencode("europe-west1")
      }
      bucket_name = {
        type            = "STRING"
        assignment_type = "USER_INPUT"
        display_name    = "Bucket Name"
        description     = "The name of the GCP storage bucket to be created."
      }
      labels = {
        type            = "CODE"
        assignment_type = "USER_INPUT"
        display_name    = "Labels"
        description     = "A list of labels to apply to the resource."
        default_value   = jsonencode("[\"env:dev\",\"team:backend\",\"project:myapp\"]")
      }
    }

    outputs = {
      bucket_name = {
        type            = "STRING"
        assignment_type = "NONE"
        display_name    = "GCP Bucket Name"
        description     = "The name of the created GCP bucket"
      }
      bucket_url = {
        type            = "STRING"
        assignment_type = "RESOURCE_URL"
        display_name    = "GCP Console"
        description     = "Opens the created bucket in the GCP console"
      }
      summary = {
        type            = "STRING"
        assignment_type = "SUMMARY"
        display_name    = "Summary"
        description     = "A markdown summary of the created GCP bucket with details"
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
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 9"
    }
  }
}
