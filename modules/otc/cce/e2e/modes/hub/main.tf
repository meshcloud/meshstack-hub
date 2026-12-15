variable "test_context" {
  type = object({
    workspace   = string
    run_id      = string
    hub_git_ref = string

    meshstack = object({
      runner_ref = object({
        kind = string
        uuid = string
      })
    })

    fixtures = object({
      otc = object({
        domain_name = string
        region      = string
        # The custom platform type the instance registered T Cloud Public as; the definition lists
        # it as its supported platform. Names differ per instance, see `otc_platform_type`.
        platform_type = string
      })
    })
  })
  nullable = false
}

variable "backplane_secrets" {
  type = object({
    otc_access_key = string
    otc_secret_key = string
  })
  sensitive = true
  nullable  = false

  validation {
    # `nullable = false` rejects only the whole object, so check the attributes.
    condition     = alltrue([for secret in values(var.backplane_secrets) : secret != null])
    error_message = "Every backplane secret must be set; the runner exports them as TF_VAR_<name>."
  }
}

locals {
  otc      = var.test_context.fixtures.otc
  auth_url = "https://iam.${local.otc.region}.otc.t-systems.com/v3"

  # What the backplane modules share. Each gets its own workload identity named after the run, so a
  # run never touches the one a landing zone in the same domain signs in through.
  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    runner_ref                  = var.test_context.meshstack.runner_ref
    supported_platforms         = [{ name = local.otc.platform_type }]
  }
}

# Sets up the workload identity only; the building block runs sign in through it. AK/SK
# authentication needs a project, and the region's own project always exists.
provider "opentelekomcloud" {
  auth_url    = local.auth_url
  domain_name = local.otc.domain_name
  tenant_name = local.otc.region
  region      = local.otc.region
  access_key  = var.backplane_secrets.otc_access_key
  secret_key  = var.backplane_secrets.otc_secret_key
}

# The block under test runs inside a network building block, so its definition is built too.
module "network" {
  source = "../../../../network"

  otc_domain_name        = local.otc.domain_name
  otc_region             = local.otc.region
  otc_auth_url           = local.auth_url
  workload_identity_name = "${var.test_context.run_id}-cce-net"
  bbd_display_name       = "${var.test_context.run_id} T Cloud Public Network"

  meshstack = local.meshstack
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

module "cce" {
  source = "../../../"

  otc_domain_name        = local.otc.domain_name
  otc_region             = local.otc.region
  otc_auth_url           = local.auth_url
  workload_identity_name = "${var.test_context.run_id}-cce"
  bbd_display_name       = "${var.test_context.run_id} T Cloud Public CCE Cluster"

  network_definition_uuid = module.network.building_block_definition.uuid
  # One per domain, and the landing zone that shares it created it.
  create_cce_admin_trust = false

  meshstack = local.meshstack
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

output "version_ref" {
  value = { uuid = module.cce.building_block_definition.version_ref.uuid }
}

output "network_version_ref" {
  value = { uuid = module.network.building_block_definition.version_ref.uuid }
}
