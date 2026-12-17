locals {
  # The provider reads a ref without a uuid as unknown, not as the shared runner.
  runner_ref = var.runner_ref.uuid == null ? null : var.runner_ref

  # Must match local.service_labels in ../meshstack_integration.tf, which offers them in meshPanel.
  services = {
    server             = "Server: VM with SSH access"
    storage_bucket     = "Storage Bucket: S3 object storage for the project's members"
    postgresql         = "PostgreSQL: managed database in the datacenter's network"
    kubernetes         = "Kubernetes: managed cluster with a node pool in the datacenter"
    container_registry = "Container Registry: private image registry"
  }

  # The services that sign in as the service user rather than the administrator.
  service_user_services = [
    local.services.server,
    local.services.postgresql,
    local.services.kubernetes,
    local.services.container_registry,
  ]
  service_user_enabled = length(setintersection(var.services, local.service_user_services)) > 0

  service_meshstack = {
    owning_workspace_identifier = var.workspace
    tags                        = local.tags.building_block
    runner_ref                  = local.runner_ref
    supported_platforms         = [{ name = module.datacenter_integration.platform_type_name }]
  }

  # The meshPanel Tags form sends each tag map as a list of {key, values} entries.
  tags = {
    landingzone    = { for e in var.tags.landingzone : e.key => e.values }
    building_block = { for e in var.tags.building_block : e.key => e.values }
  }
}

# Fails this run, rather than every datacenter building block's, when the administrator cannot sign
# in or is no administrator: listing users needs both.
data "http" "credentials_check" {
  url = "https://api.ionos.com/cloudapi/v6/um/users?depth=0&limit=1"

  request_headers = {
    Authorization = "Basic ${base64encode("${var.ionos_username}:${var.ionos_password}")}"
  }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "IONOS Cloud answered HTTP ${self.status_code} when listing users as ${var.ionos_username}. Check the password, that the user is a contract administrator, and that two-factor authentication is off for it."
    }
  }
}

resource "meshstack_location" "this" {
  lifecycle {
    enabled = !var.use_global_location
  }

  metadata = {
    name               = var.platform_identifier
    owned_by_workspace = var.workspace
  }

  spec = {
    display_name = var.platform_identifier
    description  = "IONOS Cloud location created by the IONOS Cloud Landing Zone."
  }
}

# The backplane of the service building blocks: a user who is no administrator, in a group with just
# the privileges they need. It reaches only the datacenters the datacenter building block shares with
# the group and the clusters it created itself, but every registry: that privilege is contract-wide.
# IONOS Cloud never frees a deleted user's email, so the address carries a random part and a
# recreated backplane gets a new one.
resource "random_string" "service_user" {
  lifecycle {
    enabled = local.service_user_enabled
  }

  length  = 6
  special = false
  upper   = false
}

resource "random_password" "service_user" {
  lifecycle {
    enabled = local.service_user_enabled
  }

  length      = 32
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
  special     = false
}

resource "ionoscloud_group" "services" {
  lifecycle {
    enabled = local.service_user_enabled
  }

  name = "meshstack-${var.platform_identifier}-services"

  create_datacenter      = false
  create_internet_access = contains(var.services, local.services.server)
  manage_dbaas           = contains(var.services, local.services.postgresql)
  create_k8s_cluster     = contains(var.services, local.services.kubernetes)
  manage_registry        = contains(var.services, local.services.container_registry)

  depends_on = [data.http.credentials_check]
}

resource "ionoscloud_user" "services" {
  lifecycle {
    enabled = local.service_user_enabled
  }

  # A subaddress of the administrator's, so that mail to it reaches whoever owns the administrator.
  email          = replace(var.ionos_username, "@", "+meshstack-${var.platform_identifier}-${random_string.service_user.result}@")
  first_name     = "meshStack"
  last_name      = "${var.platform_identifier} services"
  password       = random_password.service_user.result
  active         = true
  administrator  = false
  force_sec_auth = false
  group_ids      = [ionoscloud_group.services.id]
}

module "datacenter_integration" {
  source = "github.com/meshcloud/meshstack-hub//modules/ionos/datacenter?ref=${var.hub.git_ref}"

  ionos_username               = var.ionos_username
  ionos_password               = var.ionos_password
  ionos_location               = var.ionos_location
  ionos_datacenter_name_prefix = var.datacenter_name_prefix
  ionos_user_force_sec_auth    = var.ionos_user_force_sec_auth
  ionos_service_group_ids      = local.service_user_enabled ? [ionoscloud_group.services.id] : []

  # The display name is unique across the meshStack instance too, like the name.
  ionos_platform_type              = var.platform_type
  ionos_platform_type_display_name = var.platform_type == "IONOS" ? "IONOS Cloud" : "IONOS Cloud (${var.platform_type})"
  ionos_platform_type_create       = var.platform_type_create

  hub = var.hub

  meshstack = {
    owning_workspace_identifier = var.workspace
    runner_ref                  = local.runner_ref
    location_name               = var.use_global_location ? "global" : meshstack_location.this.metadata.name
    platform_identifier         = var.platform_identifier
    tags = {
      landingzone    = local.tags.landingzone
      building_block = local.tags.building_block
    }
  }

  depends_on = [data.http.credentials_check]
}

# Creates the service user, and the storage bucket integration's admin S3 key.
provider "ionoscloud" {
  username = var.ionos_username
  password = var.ionos_password
}

module "server_integration" {
  lifecycle {
    enabled = contains(var.services, local.services.server)
  }

  source = "github.com/meshcloud/meshstack-hub//modules/ionos/server?ref=${var.hub.git_ref}"

  ionos_username = ionoscloud_user.services.email
  ionos_password = random_password.service_user.result

  meshstack = local.service_meshstack
  hub       = var.hub
}

module "storage_bucket_integration" {
  lifecycle {
    enabled = contains(var.services, local.services.storage_bucket)
  }

  source = "github.com/meshcloud/meshstack-hub//modules/ionos/storage-bucket?ref=${var.hub.git_ref}"

  ionos_username = var.ionos_username
  ionos_password = var.ionos_password

  meshstack = local.service_meshstack
  hub       = var.hub
}

module "postgresql_integration" {
  lifecycle {
    enabled = contains(var.services, local.services.postgresql)
  }

  source = "github.com/meshcloud/meshstack-hub//modules/ionos/postgresql?ref=${var.hub.git_ref}"

  ionos_username = ionoscloud_user.services.email
  ionos_password = random_password.service_user.result

  meshstack = local.service_meshstack
  hub       = var.hub
}

module "kubernetes_integration" {
  lifecycle {
    enabled = contains(var.services, local.services.kubernetes)
  }

  source = "github.com/meshcloud/meshstack-hub//modules/ionos/kubernetes?ref=${var.hub.git_ref}"

  ionos_username = ionoscloud_user.services.email
  ionos_password = random_password.service_user.result

  meshstack = local.service_meshstack
  hub       = var.hub
}

module "container_registry_integration" {
  lifecycle {
    enabled = contains(var.services, local.services.container_registry)
  }

  source = "github.com/meshcloud/meshstack-hub//modules/ionos/container-registry?ref=${var.hub.git_ref}"

  ionos_username = ionoscloud_user.services.email
  ionos_password = random_password.service_user.result
  ionos_location = var.ionos_location

  meshstack = local.service_meshstack
  hub       = var.hub
}
