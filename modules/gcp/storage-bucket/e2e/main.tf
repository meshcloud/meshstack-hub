variable "test_context" {
  type = object({
    workspace   = string
    run_id      = string
    hub_git_ref = string

    meshstack = optional(object({
      runner_ref = optional(object({
        kind = string
        uuid = string
      }))
    }))

    # Set to order an already-deployed BBD version; null to build the BBD from hub source.
    bbd_version_ref = optional(object({
      uuid = string
    }))

    # Only needed to provision the backplane. This building block is workspace-level, so its
    # target_ref needs no tenant id.
    fixtures = optional(object({
      gcp = object({
        project_id = string
      })
    }))
  })
  nullable = false
}

locals {
  context_runner_ref = var.test_context.meshstack == null ? null : var.test_context.meshstack.runner_ref
}

variable "runner_switch" {
  type        = string
  default     = null
  description = "A step of the runner switch test in tests/gcp_storage_bucket_runner_switch.tftest.hcl. `released_on_old_runner` releases version 1 with the old runner. `switched` creates a draft version 2 that uses the new runner and lists the old runner as trusted. Null runs the other tests, which use the runner in `test_context.meshstack.runner_ref`."

  validation {
    condition     = var.runner_switch == null || contains(["released_on_old_runner", "switched"], coalesce(var.runner_switch, "-"))
    error_message = "runner_switch must be null, released_on_old_runner or switched."
  }
}

locals {
  runner_switch = var.runner_switch != null
  switched      = var.runner_switch == "switched"
}

data "meshstack_building_block_runner" "old" {
  count = local.runner_switch ? 1 : 0

  # meshcloud-hosted Runner (deprecated)
  metadata = {
    uuid = "98520496-627d-43e6-82da-ce499179ff3f"
  }
}

data "meshstack_building_block_runner" "new" {
  count = local.runner_switch ? 1 : 0

  # meshcloud-hosted Runner (meshStack identity)
  metadata = {
    uuid = "04c83558-6c0d-462a-ac0c-6a2326565dc2"
  }
}

provider "google" {
  # Credentials come from the environment: Application Default Credentials locally, WIF in CI.
  project = var.test_context.fixtures != null ? var.test_context.fixtures.gcp.project_id : null
}

module "gcp_storage_bucket" {
  count  = var.test_context.bbd_version_ref == null ? 1 : 0
  source = "../"

  meshstack = {
    owning_workspace_identifier    = var.test_context.workspace
    tags                           = {}
    runner_ref                     = !local.runner_switch ? local.context_runner_ref : local.switched ? data.meshstack_building_block_runner.new[0].ref : data.meshstack_building_block_runner.old[0].ref
    additional_trusted_runner_refs = local.switched ? [data.meshstack_building_block_runner.old[0].ref] : []
    original_runner_ref            = local.switched ? data.meshstack_building_block_runner.old[0].ref : null
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = var.runner_switch != "released_on_old_runner"
  }

  bbd_display_name = "${var.test_context.run_id} GCP Storage Bucket"

  gcp_project_id = var.test_context.fixtures.gcp.project_id

  backplane_service_account_id = "${var.test_context.run_id}-storage-sa"

  workload_identity = {
    pool_identifier = local.runner_switch ? "${var.test_context.run_id}-wfm" : "${var.test_context.run_id}-wif"
  }
}

data "meshstack_building_block_definition" "this" {
  count = local.runner_switch ? 1 : 0

  metadata = {
    uuid = module.gcp_storage_bucket[0].building_block_definition.uuid
  }
}

locals {
  hub_version_ref = local.runner_switch ? { uuid = data.meshstack_building_block_definition.this[0].version_latest_release.uuid } : { uuid = one(module.gcp_storage_bucket[*].building_block_definition.version_ref.uuid) }
  version_ref     = var.test_context.bbd_version_ref != null ? var.test_context.bbd_version_ref : local.hub_version_ref

  bucket_name = "${var.test_context.run_id}-bucket"
  location    = "europe-west1"
}

resource "meshstack_building_block" "this" {
  # Nothing references the workload identity pool, so without this OpenTofu destroys it in parallel
  # with the delete run and the delete run can no longer authenticate against GCP.
  depends_on          = [module.gcp_storage_bucket]
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = local.version_ref

    display_name = "${var.test_context.run_id}-storage-bucket"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = {
      bucket_name = { value = jsonencode(local.bucket_name) }
      location    = { value = jsonencode(local.location) }
      # CODE inputs are parsed as HCL by the runner, so the value is encoded twice.
      labels = { value = jsonencode(jsonencode(local.switched ? ["env:hub-e2e", "team:smoke-test", "runner:switched"] : ["env:hub-e2e", "team:smoke-test"])) }
    }
  }
}
