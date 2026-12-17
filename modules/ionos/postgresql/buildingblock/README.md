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
<!-- END_TF_DOCS -->
