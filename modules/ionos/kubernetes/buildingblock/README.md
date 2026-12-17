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
none. IONOS Cloud issues it for the user that requests it, here the contract administrator of the
integration, and it grants cluster-admin access.

## Authentication

The provider signs in as a contract administrator with `IONOS_USERNAME` and `IONOS_PASSWORD`, which
the integration stores as static inputs, the password as a sensitive one. IONOS Cloud has no
workload identity federation. Two-factor authentication must be off for the administrator, or the
API rejects its password.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
