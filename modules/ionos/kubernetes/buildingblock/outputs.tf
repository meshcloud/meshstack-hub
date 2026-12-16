output "cluster_id" {
  value       = ionoscloud_k8s_cluster.this.id
  description = "ID of the Kubernetes cluster."
}

output "cluster_name" {
  value       = ionoscloud_k8s_cluster.this.name
  description = "Name of the Kubernetes cluster."
}

output "k8s_version" {
  value       = ionoscloud_k8s_cluster.this.k8s_version
  description = "Kubernetes version of the cluster."
}

output "api_endpoint" {
  value       = local.api_endpoint
  description = "URL of the Kubernetes API."
}

# Holds a token with cluster-admin access; the application team owns the cluster and needs it.
output "kubeconfig" {
  value       = local.kubeconfig
  sensitive   = true
  description = "Kubeconfig with cluster-admin access."
}

output "dcd_url" {
  value       = "https://dcd.ionos.com/latest/"
  description = "Data Center Designer, which lists the cluster under Containers > Managed Kubernetes."
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    The Kubernetes ${ionoscloud_k8s_cluster.this.k8s_version} cluster `${ionoscloud_k8s_cluster.this.name}` runs ${var.node_count} worker node(s)
    with ${var.node_cores} vCPU(s) and ${var.node_ram_gb} GiB RAM each in your datacenter.

    | | |
    |---|---|
    | Cluster | `${ionoscloud_k8s_cluster.this.id}` ([Open in Data Center Designer](https://dcd.ionos.com/latest/)) |
    | Kubernetes API | `${local.api_endpoint}` |

    Copy the *Kubeconfig* output of this building block into a file and point kubectl at it:

    ```sh
    export KUBECONFIG=./kubeconfig.yaml
    kubectl get nodes
    ```

    The kubeconfig carries a cluster-admin token. Keep it out of repositories and chat.
  EOT
}
