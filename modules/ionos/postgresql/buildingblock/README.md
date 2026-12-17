---
name: IONOS Cloud PostgreSQL
supportedPlatforms:
  - ionos
description: Provisions a managed single-node PostgreSQL cluster (IONOS DBaaS) connected to a private LAN of the tenant's IONOS Cloud datacenter.
# The credentials of an IONOS Cloud user arrive as static inputs. The ionos-landingzone reference
# architecture creates that user, one for all its service building blocks (its README says why), so
# this module has no backplane of its own.
requiresBackplane: false
---

# IONOS Cloud PostgreSQL Building Block

Creates an IONOS DBaaS PostgreSQL cluster (API v2) with one instance, a database and the user that
owns it, connected to a private LAN of the tenant's datacenter. The cluster is created in the
datacenter's location; its backups go to the IONOS Object Storage region in `backup_location`. The
admin password is generated, and handed out as the `admin_password` output.

Creating a cluster took 6 minutes and deleting it 2.5 in a test in `de/fra`; IONOS documents up
to 30 minutes.

## Network access

A DBaaS cluster has no public endpoint. It gets one IP address in one private LAN, and only servers
with a NIC in that LAN reach it. `host` is a DNS name under `postgresql.<region>.ionoscloud.com` that
resolves publicly to that private IP, and matches the cluster's Let's Encrypt certificate.

- **Without `lan_id`** the building block creates a private LAN named like the cluster and puts the
  cluster on `192.168.1.2/24` (or `ip_address`). A server reaches it through a NIC in that LAN with
  a fixed IP in the same /24, such as `192.168.1.20`: the IONOS DHCP hands the NIC's IP to the
  server.
- **With `lan_id`** the cluster joins an existing LAN, and `ip_address` is required. IONOS has no
  IP address management for databases: in a LAN whose servers take their IPs from the IONOS DHCP,
  the address must be in the /24 the DHCP hands out (see a server's NIC), from `x.x.x.2` to
  `x.x.x.10`, which the DHCP never assigns. IONOS forbids `10.208.0.0/12`, `10.233.0.0/18`,
  `10.233.64.0/18` and `192.168.230.0/24`.

A LAN with a cluster in it cannot be deleted.

## Sizing

The cluster has one instance and no standby. The smallest IONOS creates is 1 core, 4 GB memory and
10 GB storage, which are the defaults of the integration. Storage is SSD Premium, the only type of
the v2 API, and can grow but not shrink.

## Authentication

The building block signs in with `IONOS_USERNAME` and `IONOS_PASSWORD`, which the integration
stores, as in [`ionos/datacenter`](../../datacenter). The regional DBaaS API accepts no password, only a
token, so the pre-run script `prerun.sh` trades them for a token that expires after three hours,
longer than a run takes, and writes it to the file `ionos_token`, which the provider reads. The
token thus reaches neither the plan nor the state. Without the file, as outside meshStack, the
provider reads `IONOS_TOKEN` from the environment; run `IONOS_USERNAME=… IONOS_PASSWORD=…
./prerun.sh` to create the file locally.

The user needs the DBaaS privilege and edit access to the tenants' datacenters, for example a
contract administrator.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_ionoscloud"></a> [ionoscloud](#requirement\_ionoscloud) | >= 6.7.44, < 7 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.6.0, < 4 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ionoscloud_lan.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/lan) | resource |
| [ionoscloud_pg_cluster_v2.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/pg_cluster_v2) | resource |
| [random_password.admin](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [ionoscloud_datacenter.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/data-sources/datacenter) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_admin_username"></a> [admin\_username](#input\_admin\_username) | Name of the user the cluster is created with, who owns the database. | `string` | n/a | yes |
| <a name="input_backup_location"></a> [backup\_location](#input\_backup\_location) | IONOS Object Storage region the backups are stored in, for example `eu-central-4` (Frankfurt) or `eu-central-3` (Berlin). | `string` | n/a | yes |
| <a name="input_backup_retention_days"></a> [backup\_retention\_days](#input\_backup\_retention\_days) | Number of days IONOS keeps the backups. | `number` | n/a | yes |
| <a name="input_cores"></a> [cores](#input\_cores) | CPU cores of the database server. | `number` | n/a | yes |
| <a name="input_database_name"></a> [database\_name](#input\_database\_name) | Name of the database the cluster is created with. | `string` | n/a | yes |
| <a name="input_datacenter_id"></a> [datacenter\_id](#input\_datacenter\_id) | ID of the datacenter the cluster is connected to, the meshStack tenant's platform tenant ID. The cluster is created in its location. | `string` | n/a | yes |
| <a name="input_ip_address"></a> [ip\_address](#input\_ip\_address) | IP address and prefix length of the cluster in the LAN, such as `192.168.1.2/24`. Required with `lan_id`: in a LAN whose servers take their IPs from the IONOS DHCP, it is an address from x.x.x.2 to x.x.x.10 of that LAN's /24, which the DHCP never hands out. Null, which needs a LAN of its own, takes `192.168.1.2/24`. | `string` | `null` | no |
| <a name="input_lan_id"></a> [lan\_id](#input\_lan\_id) | ID of an existing private LAN in the datacenter to connect the cluster to, for example the LAN of the servers that use it. Null creates a private LAN for the cluster. | `string` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the cluster, and of the LAN the building block creates for it. | `string` | n/a | yes |
| <a name="input_postgres_version"></a> [postgres\_version](#input\_postgres\_version) | PostgreSQL major version. | `string` | n/a | yes |
| <a name="input_ram"></a> [ram](#input\_ram) | Memory of the database server in GB. | `number` | n/a | yes |
| <a name="input_storage_size"></a> [storage\_size](#input\_storage\_size) | SSD Premium storage of the database server in GB. Can grow, never shrink. | `number` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_admin_password"></a> [admin\_password](#output\_admin\_password) | Password of `admin_username`. |
| <a name="output_admin_username"></a> [admin\_username](#output\_admin\_username) | Name of the user that owns the database. |
| <a name="output_cluster_id"></a> [cluster\_id](#output\_cluster\_id) | ID of the DBaaS PostgreSQL cluster. |
| <a name="output_database"></a> [database](#output\_database) | Name of the database clients connect to. |
| <a name="output_host"></a> [host](#output\_host) | DNS name of the cluster. It resolves to `ip_address`, which only the LAN reaches, and matches the cluster's TLS certificate. |
| <a name="output_ip_address"></a> [ip\_address](#output\_ip\_address) | Private IP address of the cluster in the LAN. |
| <a name="output_lan_id"></a> [lan\_id](#output\_lan\_id) | ID of the private LAN the cluster is in. Servers connect to the cluster through a NIC in it. |
| <a name="output_port"></a> [port](#output\_port) | Port the cluster listens on. |
| <a name="output_postgres_version"></a> [postgres\_version](#output\_postgres\_version) | PostgreSQL major version the cluster runs. |
| <a name="output_summary"></a> [summary](#output\_summary) | Markdown summary shown in meshPanel after the run. |
<!-- END_TF_DOCS -->
