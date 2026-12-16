---
name: IONOS Cloud Server
supportedPlatforms:
  - ionos
description: Deploys an IONOS Cloud VM with a generated SSH key and an optional personal cloud-init.
# The contract administrator's credentials arrive as static inputs, and IONOS Cloud has no workload
# identity to trust, so there is nothing to set up cloud-side beforehand.
requiresBackplane: false
---

## What this provisions

A single IONOS Cloud VM in the tenant's datacenter (server, boot volume, public LAN and a firewall
rule on its NIC) reachable over SSH. The module generates an ED25519 key pair, puts the public half
on the VM and returns the private half as a sensitive output, so the owner can log in the moment the
run finishes without pre-seeding a key. An optional personal cloud-init runs on first boot.

The NIC sits in a public LAN and gets its public IP over DHCP. That IP belongs to the NIC, so it
survives in-place changes such as a new SSH CIDR or more cores; only replacing the server changes
it. The NIC firewall is active and allows TCP 22 from a caller-chosen CIDR and nothing else inbound;
replies to the VM's own outbound connections pass.

The server is a `VCPU` server by default: shared vCPUs, any number of cores and GB of RAM, billed
below `ENTERPRISE` (dedicated cores). `CUBE` servers come in fixed templates only and are not
supported.

## Authentication

The provider signs in with `IONOS_USERNAME` and `IONOS_PASSWORD` from the integration, like
[`ionos/datacenter`](../../datacenter/buildingblock/README.md#authentication).

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
