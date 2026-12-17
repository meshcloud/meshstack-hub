---
name: IONOS Cloud Kubernetes Cluster
supportedPlatforms:
  - ionos
description: |
  Provisions an IONOS Cloud Managed Kubernetes cluster with one node pool in a project's virtual datacenter.
# The credentials of an IONOS Cloud user arrive as static inputs. The ionos-landingzone reference
# architecture creates that user, one for all its service building blocks (its README says why), so
# this module has no backplane of its own.
requiresBackplane: false
---

# IONOS Cloud Kubernetes Cluster Building Block

Creates an IONOS Cloud Managed Kubernetes cluster with a public Kubernetes API and one node pool
`<name>-pool`. The cluster itself belongs to the contract; the node pool's worker nodes are servers
in the virtual datacenter of the meshStack tenant, whose ID meshStack passes in as the platform
tenant ID.

The worker nodes are vCPU servers with an SSD each, placed by IONOS Cloud in any availability zone.
Cluster and node pool share one maintenance window, in which IONOS Cloud upgrades the Kubernetes
patch level. The provider ignores those upgrades, so they don't show up as drift.

Creating the cluster and a one-node pool took about 5 minutes in testing, but can take up to 40.
The datacenter cannot be deleted while the node pool is still in it. The node count can change in
place; IONOS Cloud refuses to change the cores of an existing node pool, so its node size is fixed.

## Kubeconfig

The `kubeconfig` output comes from the `ionoscloud_k8s_cluster` data source, since the resource has
none. IONOS Cloud issues it for the user that requests it, and it grants cluster-admin access.

## Authentication

The provider signs in with `IONOS_USERNAME` and `IONOS_PASSWORD`, which the integration stores as
static inputs, the password as a sensitive one. The user needs the privilege to create Kubernetes
clusters and edit access to the tenants' datacenters, for example a contract administrator.
Two-factor authentication must be off for it, or the API rejects its password.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_ionoscloud"></a> [ionoscloud](#requirement\_ionoscloud) | >= 6.7.0, < 7 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ionoscloud_k8s_cluster.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/k8s_cluster) | resource |
| [ionoscloud_k8s_node_pool.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/k8s_node_pool) | resource |
| [ionoscloud_k8s_cluster.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/data-sources/k8s_cluster) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_datacenter_id"></a> [datacenter\_id](#input\_datacenter\_id) | ID of the virtual datacenter the worker nodes run in, the platform tenant ID of the meshStack tenant. | `string` | n/a | yes |
| <a name="input_k8s_version"></a> [k8s\_version](#input\_k8s\_version) | Kubernetes version the cluster and its node pool are created with, e.g. `1.35.10`. Must be one IONOS Cloud still offers. IONOS Cloud upgrades the patch level in the maintenance window. | `string` | n/a | yes |
| <a name="input_maintenance_window"></a> [maintenance\_window](#input\_maintenance\_window) | When IONOS Cloud may upgrade the cluster and its node pool, e.g. `03:00:00Z` on `Sunday`. | <pre>object({<br/>    day_of_the_week = string<br/>    time            = string<br/>  })</pre> | <pre>{<br/>  "day_of_the_week": "Sunday",<br/>  "time": "03:00:00Z"<br/>}</pre> | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the cluster. Also names its node pool, `<name>-pool`. | `string` | n/a | yes |
| <a name="input_node_cores"></a> [node\_cores](#input\_node\_cores) | vCPU cores of each worker node. | `number` | n/a | yes |
| <a name="input_node_count"></a> [node\_count](#input\_node\_count) | Number of worker nodes. | `number` | n/a | yes |
| <a name="input_node_ram_gb"></a> [node\_ram\_gb](#input\_node\_ram\_gb) | RAM of each worker node in GiB. | `number` | n/a | yes |
| <a name="input_node_storage_gb"></a> [node\_storage\_gb](#input\_node\_storage\_gb) | Size of each worker node's SSD in GB. | `number` | `20` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_api_endpoint"></a> [api\_endpoint](#output\_api\_endpoint) | URL of the Kubernetes API. |
| <a name="output_cluster_id"></a> [cluster\_id](#output\_cluster\_id) | ID of the Kubernetes cluster. |
| <a name="output_cluster_name"></a> [cluster\_name](#output\_cluster\_name) | Name of the Kubernetes cluster. |
| <a name="output_dcd_url"></a> [dcd\_url](#output\_dcd\_url) | Data Center Designer, which lists the cluster under Containers > Managed Kubernetes. |
| <a name="output_k8s_version"></a> [k8s\_version](#output\_k8s\_version) | Kubernetes version of the cluster. |
| <a name="output_kubeconfig"></a> [kubeconfig](#output\_kubeconfig) | Kubeconfig with cluster-admin access. |
| <a name="output_summary"></a> [summary](#output\_summary) | Markdown summary shown in meshPanel after the run. |
<!-- END_TF_DOCS -->
