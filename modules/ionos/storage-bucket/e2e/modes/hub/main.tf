variable "test_context" {
  type = object({
    hub_git_ref = string
    workspace   = string
    run_id      = string

    fixtures = object({
      ionos = object({
        # The custom platform type the instance registered IONOS Cloud as; the definition lists it
        # as its supported platform. Names differ per instance, see `ionos_platform_type`.
        platform_type = string
      })
    })
  })
  nullable = false
}

variable "backplane_secrets" {
  type = object({
    ionos_username = string
    ionos_password = string
  })
  sensitive = true
  nullable  = false

  validation {
    # `nullable = false` rejects only the whole object, so check the attributes.
    condition     = alltrue([for secret in values(var.backplane_secrets) : secret != null])
    error_message = "Every backplane secret must be set; the runner exports them as TF_VAR_<name>."
  }
}

# The integration creates the administrator's S3 key the definition stores, one per run. It is
# deleted with the definition.
provider "ionoscloud" {
  username = var.backplane_secrets.ionos_username
  password = var.backplane_secrets.ionos_password
}

module "storage_bucket" {
  source = "../../../"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    supported_platforms         = [{ name = var.test_context.fixtures.ionos.platform_type }]
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} IONOS Cloud Object Storage Bucket"

  ionos_username = nonsensitive(var.backplane_secrets.ionos_username)
  ionos_password = var.backplane_secrets.ionos_password
}

output "version_ref" {
  value = { uuid = module.storage_bucket.building_block_definition.version_ref.uuid }
}
