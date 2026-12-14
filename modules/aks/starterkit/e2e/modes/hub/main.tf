# Builds the github-repository and github-connector definitions the starter kit creates its child
# building blocks from, with an ephemeral connector backplane on the dev AKS cluster, and orders
# tenants on the long-lived AKS platform of that cluster.
variable "test_context" {
  type = object({
    hub_git_ref = string
    workspace   = string
    run_id      = string

    fixtures = object({
      azure = object({
        entra_tenant_id = string
      })
      github = object({
        owner = string
      })
      aks = object({
        subscription_id     = string
        resource_group_name = string
        cluster_name        = string
        platform_uuid       = string
        landing_zone_name   = string
      })
    })
  })
  nullable = false
}

variable "backplane_secrets" {
  type = object({
    github_app_id              = string
    github_app_installation_id = string
    github_app_private_key     = string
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
  aks    = var.test_context.fixtures.aks
  github = var.test_context.fixtures.github

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    tags                        = {}
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

data "azurerm_kubernetes_cluster" "aks" {
  name                = local.aks.cluster_name
  resource_group_name = local.aks.resource_group_name
}

module "connector_backplane" {
  source = "../../../../github-connector/backplane"

  resource_prefix = "${var.test_context.run_id}-ghc"
  aks = {
    cluster_name        = local.aks.cluster_name
    resource_group_name = local.aks.resource_group_name
  }
  acr = {
    location = "germanywestcentral"
  }

  # The cluster has one already, and every connector on it binds to that name.
  create_clusterissuer_reader = false
}

module "github_repository" {
  source = "../../../../../github/repository"

  meshstack = local.meshstack
  hub       = local.hub

  bbd_display_name = "${var.test_context.run_id} GitHub Repository"

  github = {
    org                 = local.github.owner
    app_id              = var.backplane_secrets.github_app_id
    app_installation_id = var.backplane_secrets.github_app_installation_id
    app_pem_file        = var.backplane_secrets.github_app_private_key
  }
}

module "github_connector" {
  source = "../../../../github-connector"

  meshstack = local.meshstack
  hub       = local.hub

  bbd_display_name = "${var.test_context.run_id} GitHub Actions AKS Connector"

  github = {
    repo_definition_uuid = module.github_repository.building_block_definition.uuid
    org                  = local.github.owner
    app_id               = var.backplane_secrets.github_app_id
    app_installation_id  = var.backplane_secrets.github_app_installation_id
    app_pem_file         = var.backplane_secrets.github_app_private_key
  }

  aks = {
    connector_config_tf_base64 = base64encode(module.connector_backplane.config_tf)
  }
}

module "aks_starterkit" {
  source = "../../../"

  meshstack = local.meshstack
  hub       = local.hub

  bbd_display_name = "${var.test_context.run_id} AKS Starterkit"

  platform_ref = { uuid = local.aks.platform_uuid }
  landing_zone_refs = {
    dev  = { name = local.aks.landing_zone_name }
    prod = { name = local.aks.landing_zone_name }
  }

  building_block_definition_version_refs = {
    "git-repository"           = module.github_repository.building_block_definition.version_ref
    "github-actions-connector" = module.github_connector.building_block_definition.version_ref
  }

  github_org = local.github.owner
  # Its manifests need the `letsencrypt` ClusterIssuer the dev cluster has. Its ingress host is not
  # in DNS, so nothing probes the app.
  github_template_repo_path = "likvid-bank/aks-starterkit-template"
  apps_base_domain          = "likvid-k8s.msh.host"
  archive_repo_on_destroy   = false

  project_tags = {
    dev = {
      environment     = ["dev"]
      confidentiality = ["Internal"]
    }
    prod = {
      environment     = ["prod"]
      confidentiality = ["Internal"]
    }
  }
}

output "version_ref" {
  value = module.aks_starterkit.building_block_definition.version_ref
}
