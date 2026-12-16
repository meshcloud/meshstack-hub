# DBaaS clusters live in a region, the datacenter in a location of it; the cluster must be in the
# location of the datacenter it connects to.
data "ionoscloud_datacenter" "this" {
  id = var.datacenter_id
}

locals {
  create_lan = var.lan_id == null
  lan_id     = local.create_lan ? ionoscloud_lan.this.id : var.lan_id

  # From the x.x.x.2 to x.x.x.10 range IONOS keeps free of DHCP leases for managed services.
  ip_address = coalesce(var.ip_address, "192.168.1.2/24")
  host_ip    = split("/", local.ip_address)[0]
}

# A private LAN without servers yet, so it has no DHCP subnet the cluster's address must fall into.
resource "ionoscloud_lan" "this" {
  lifecycle {
    enabled = local.create_lan
  }

  datacenter_id = var.datacenter_id
  name          = var.name
  public        = false
}

# Alphanumeric only, so the password needs no escaping in a connection URI or shell.
resource "random_password" "admin" {
  length  = 32
  special = false
}

resource "ionoscloud_pg_cluster_v2" "this" {
  name        = var.name
  description = "Managed by meshStack."
  version     = var.postgres_version
  location    = data.ionoscloud_datacenter.this.location

  # A single instance has no standby to replicate to; the mode only matters from two on.
  replication_mode = "ASYNCHRONOUS"

  instances = {
    count        = 1
    cores        = var.cores
    ram          = var.ram
    storage_size = var.storage_size
  }

  connections = {
    datacenter_id            = var.datacenter_id
    lan_id                   = local.lan_id
    primary_instance_address = local.ip_address
  }

  backup = {
    location       = var.backup_location
    retention_days = var.backup_retention_days
  }

  maintenance_window = {
    day_of_the_week = "Sunday"
    time            = "03:00:00"
  }

  credentials = {
    database = var.database_name
    username = var.admin_username
    # Write-only: the provider sends the password but never stores it, so a new password needs a new
    # version for the provider to send it again.
    password         = random_password.admin.result
    password_version = "1"
  }
}
