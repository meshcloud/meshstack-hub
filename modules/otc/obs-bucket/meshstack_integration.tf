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

variable "otc_domain_name" {
  type        = string
  description = "T Cloud Public domain (account) name, e.g. `OTC-EU-DE-00000000001000000000`."
}

variable "otc_region" {
  type        = string
  default     = "eu-de"
  description = "T Cloud Public region buckets are created in."
}

variable "otc_auth_url" {
  type        = string
  default     = "https://iam.eu-de.otc.t-systems.com/v3"
  description = "IAM endpoint the building block authenticates against."
}

variable "workload_identity_name" {
  type        = string
  default     = "meshstack-obs-bucket"
  description = "Name of the identity provider and IAM group the building block signs in through. Unique across the domain."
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
    supported_platforms = optional(list(object({
      kind = optional(string)
      name = optional(string)
      uuid = optional(string)
    })), [{ name = "OTC" }])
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
  versions                       = meshstack_building_block_definition.this.versions
}

# Runs sign in through workload identity federation, so the definition carries no access key. This
# module's own provider credentials only set up the identity provider and its group.
module "backplane" {
  source = "github.com/meshcloud/meshstack-hub//modules/otc/obs-bucket/backplane?ref=${var.hub.git_ref}"

  name = var.workload_identity_name
  workload_identity_federation = {
    issuer   = module.runner.issuer
    subject  = meshstack_building_block_definition.this.version_latest.workload_identity_federation.subject
    audience = module.runner.audience
  }

  runner_uuid               = module.runner.ref.uuid
  original_runner_uuid      = var.meshstack.original_runner_ref == null ? null : lookup(module.runner.entry_runner_uuids, var.meshstack.original_runner_ref.uuid, var.meshstack.original_runner_ref.uuid)
  trusted_runner_identities = module.runner.trusted_identities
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
    display_name        = coalesce(var.bbd_display_name, "T Cloud Public OBS Bucket")
    symbol              = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/otc/obs-bucket/buildingblock/logo.png"
    description         = coalesce(var.bbd_description, "Creates a private, KMS-encrypted OBS bucket with an access key that works only for that bucket.")
    support_url         = "https://console.otc.t-systems.com"
    target_type         = "TENANT_LEVEL"
    run_transparency    = true
    supported_platforms = var.meshstack.supported_platforms

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    This building block creates a private T Cloud Public OBS bucket, encrypted with its own KMS key,
    and an access key that works for this bucket only. Your application talks to it through the
    S3-compatible OBS endpoint, and the members of your project see the bucket in the T Cloud Public
    console.

    ## 🎯 When to use it

    Use this building block when you:
    - need object storage for files, backups or build artifacts;
    - want credentials for one application that cannot reach any other bucket.

    ## 💡 Usage examples

    **Example 1: Storing user uploads**
    A web application stores uploaded documents in the bucket. It reads the endpoint and the access
    and secret key from the building block outputs and uses any S3 client library.

    **Example 2: Backups with history**
    A nightly job writes database dumps to the bucket. With versioning on, an overwritten or deleted
    dump can still be restored.

    ## 📝 Good to know

    - Leave the bucket name empty to get one derived from your project name. A chosen name must be
      unique across all of T Cloud Public.
    - Admins and users of your project can read and write the bucket's objects in the console,
      readers can only read them. The console's bucket list also shows other buckets' names, but not
      their content.
    - Deleting the building block keeps a bucket that still holds objects, unless you allowed it to
      delete them.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Create the bucket, its KMS key and the scoped access user | ✅ | ❌ |
    | Keep the bucket private and encrypted | ✅ | ❌ |
    | Store the access and secret key safely in the application | ❌ | ✅ |
    | Manage the objects and their lifecycle | ❌ | ✅ |
    EOT
    ))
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
        repository_path                = "modules/otc/obs-bucket/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        use_mesh_http_backend_fallback = true
        pre_run_script                 = file("${path.module}/../workload-identity/prerun.sh")
      }
    }

    inputs = {
      project_id = {
        display_name    = "Project ID"
        description     = "Application project the bucket is named after."
        type            = "STRING"
        assignment_type = "PLATFORM_TENANT_ID"
      }

      region = {
        display_name    = "Region"
        description     = "Region the bucket and its KMS key are created in."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.otc_region)
      }

      bucket_name = {
        display_name                   = "Bucket Name"
        description                    = "Leave empty to derive a name from the project. A chosen name must be unique across all of T Cloud Public."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        is_optional                    = true
        value_validation_regex         = "^[a-z0-9][a-z0-9-]{1,25}[a-z0-9]$"
        validation_regex_error_message = "3-27 lowercase letters, digits and hyphens, starting and ending with a letter or digit."
      }

      enable_versioning = {
        display_name           = "Keep Object Versions"
        description            = "Keep previous versions of overwritten and deleted objects."
        type                   = "BOOLEAN"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(true)
        updateable_by_consumer = true
      }

      force_destroy = {
        display_name           = "Delete Objects With the Bucket"
        description            = "Delete all objects when the building block is deleted. Otherwise a bucket with objects in it is kept."
        type                   = "BOOLEAN"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(false)
        updateable_by_consumer = true
      }

      OTC_FEDERATED_TOKEN_FILE = {
        display_name    = "OTC Federated Token File"
        description     = "Path to the run token the pre-run script exchanges for temporary credentials."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(module.runner.token_path)
      }

      OS_AUTH_URL = {
        display_name    = "OTC Auth URL"
        description     = "IAM endpoint the provider authenticates against."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.otc_auth_url)
      }

      OS_DOMAIN_NAME = {
        display_name    = "OTC Domain Name"
        description     = "T Cloud Public domain the building block acts in."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.otc_domain_name)
      }

      OTC_IDENTITY_PROVIDER = {
        display_name    = "OTC Identity Provider"
        description     = "Identity provider the pre-run script exchanges the run token at."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(module.backplane.identity_provider_name)
      }
    }

    outputs = {
      bucket_name = {
        display_name    = "Bucket Name"
        type            = "STRING"
        assignment_type = "NONE"
      }

      obs_endpoint = {
        display_name    = "OBS Endpoint"
        type            = "STRING"
        assignment_type = "NONE"
      }

      access_key = {
        display_name    = "Access Key"
        type            = "STRING"
        assignment_type = "NONE"
      }

      secret_key = {
        display_name    = "Secret Key"
        type            = "STRING"
        assignment_type = "NONE"
        sensitive       = {}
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
    opentelekomcloud = {
      source  = "opentelekomcloud/opentelekomcloud"
      version = ">= 1.37.0, < 2"
    }
  }
}
