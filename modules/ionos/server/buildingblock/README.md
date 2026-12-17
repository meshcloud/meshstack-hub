---
name: IONOS Cloud Server
supportedPlatforms:
  - ionos
description: Deploys an IONOS Cloud VM with a generated SSH key and an optional personal cloud-init.
# The credentials of an IONOS Cloud user arrive as static inputs. The ionos-landingzone reference
# architecture creates that user, one for all its service building blocks (its README says why), so
# this module has no backplane of its own.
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
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_ionoscloud"></a> [ionoscloud](#requirement\_ionoscloud) | >= 6.7.0, < 7 |
| <a name="requirement_tls"></a> [tls](#requirement\_tls) | >= 4.0.0, < 5 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ionoscloud_firewall.ssh](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/firewall) | resource |
| [ionoscloud_lan.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/lan) | resource |
| [ionoscloud_server.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/server) | resource |
| [tls_private_key.ssh](https://registry.terraform.io/providers/hashicorp/tls/latest/docs/resources/private_key) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_cloud_init"></a> [cloud\_init](#input\_cloud\_init) | Optional personal cloud-init (`#cloud-config` or a shell script) applied on first boot. Null boots the image unmodified. | `string` | `null` | no |
| <a name="input_cores"></a> [cores](#input\_cores) | Number of vCPUs of the VM. | `number` | n/a | yes |
| <a name="input_datacenter_id"></a> [datacenter\_id](#input\_datacenter\_id) | IONOS datacenter the VM is created in, the platform tenant ID of the meshStack tenant. | `string` | n/a | yes |
| <a name="input_disk_size_gb"></a> [disk\_size\_gb](#input\_disk\_size\_gb) | Size of the VM boot volume in GB. | `number` | n/a | yes |
| <a name="input_image_alias"></a> [image\_alias](#input\_image\_alias) | IONOS image alias the VM boots from, e.g. `ubuntu:24.04`. | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the VM, reused for its LAN, NIC and boot volume, and as its hostname. | `string` | n/a | yes |
| <a name="input_ram_gb"></a> [ram\_gb](#input\_ram\_gb) | RAM of the VM in GB. | `number` | n/a | yes |
| <a name="input_server_type"></a> [server\_type](#input\_server\_type) | IONOS server type: `VCPU` (shared vCPUs) or `ENTERPRISE` (dedicated cores). | `string` | n/a | yes |
| <a name="input_ssh_allowed_cidr"></a> [ssh\_allowed\_cidr](#input\_ssh\_allowed\_cidr) | CIDR allowed to reach the VM on TCP 22. Narrow it to an office range; 0.0.0.0/0 exposes SSH to the internet. | `string` | n/a | yes |
| <a name="input_ssh_username"></a> [ssh\_username](#input\_ssh\_username) | Login user the IONOS image puts the SSH key on, reported in the SSH command output. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_public_ip"></a> [public\_ip](#output\_public\_ip) | Public IP the VM is reachable on over SSH. |
| <a name="output_server_id"></a> [server\_id](#output\_server\_id) | ID of the IONOS server. |
| <a name="output_server_url"></a> [server\_url](#output\_server\_url) | Data Center Designer, where the server shows in its datacenter. |
| <a name="output_ssh_command"></a> [ssh\_command](#output\_ssh\_command) | Ready-to-use SSH command once the generated private key is on disk (see ssh\_private\_key). |
| <a name="output_ssh_private_key"></a> [ssh\_private\_key](#output\_ssh\_private\_key) | Generated OpenSSH private key to log into the VM. Save it to a file, chmod 600, and pass it with ssh -i. |
| <a name="output_ssh_username"></a> [ssh\_username](#output\_ssh\_username) | Login user for the VM, as the IONOS image sets it up. |
| <a name="output_summary"></a> [summary](#output\_summary) | Markdown summary shown in meshPanel after the run. |
<!-- END_TF_DOCS -->
