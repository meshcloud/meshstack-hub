resource "ionoscloud_k8s_cluster" "this" {
  name        = var.name
  k8s_version = var.k8s_version

  maintenance_window {
    day_of_the_week = var.maintenance_window.day_of_the_week
    time            = var.maintenance_window.time
  }
}

# The cluster belongs to the contract, not to a datacenter; only its node pool sits in the team's
# datacenter, as servers there.
resource "ionoscloud_k8s_node_pool" "this" {
  name           = "${var.name}-pool"
  k8s_cluster_id = ionoscloud_k8s_cluster.this.id
  datacenter_id  = var.datacenter_id
  # Follows the cluster's version, which IONOS Cloud raises with every patch upgrade.
  k8s_version = ionoscloud_k8s_cluster.this.k8s_version

  node_count        = var.node_count
  availability_zone = "AUTO"
  # Shared vCPUs: cheaper than dedicated cores, and with no CPU family to pick per location.
  server_type  = "VCPU"
  cores_count  = var.node_cores
  ram_size     = var.node_ram_gb * 1024
  storage_type = "SSD"
  storage_size = var.node_storage_gb

  maintenance_window {
    day_of_the_week = var.maintenance_window.day_of_the_week
    time            = var.maintenance_window.time
  }
}

# The resource has no kubeconfig; the data source fetches it from the API.
data "ionoscloud_k8s_cluster" "this" {
  id = ionoscloud_k8s_cluster.this.id

  depends_on = [ionoscloud_k8s_node_pool.this]
}

locals {
  kubeconfig   = data.ionoscloud_k8s_cluster.this.kube_config
  api_endpoint = yamldecode(local.kubeconfig).clusters[0].cluster.server
}
