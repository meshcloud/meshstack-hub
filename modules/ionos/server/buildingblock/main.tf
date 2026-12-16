# A freshly created VM carries no key the owner holds, so the key pair is generated here instead of
# taken as an input: IONOS only ever gets the public half, and the private half leaves as a sensitive
# output the owner reads once to log in.
resource "tls_private_key" "ssh" {
  algorithm = "ED25519"
}

# A public LAN connects its NICs straight to the internet, and IONOS hands each one a public IP over
# DHCP. That IP belongs to the NIC and stays with it until the NIC is deleted, so no reserved IP
# block is needed for a stable address.
resource "ionoscloud_lan" "this" {
  datacenter_id = var.datacenter_id
  name          = var.name
  public        = true
}

resource "ionoscloud_server" "this" {
  datacenter_id = var.datacenter_id
  name          = var.name
  type          = var.server_type
  cores         = var.cores
  ram           = var.ram_gb * 1024
  # An alias such as `ubuntu:24.04` follows IONOS's own republishing, where an image id would pin
  # one build per location.
  image_name = var.image_alias
  ssh_keys   = [tls_private_key.ssh.public_key_openssh]

  volume {
    name      = var.name
    size      = var.disk_size_gb
    disk_type = "SSD Standard"
    # IONOS takes cloud-init only base64 encoded, and only when the volume is created.
    user_data = var.cloud_init == null ? null : base64encode(var.cloud_init)
  }

  nic {
    name            = var.name
    lan             = ionoscloud_lan.this.id
    dhcp            = true
    firewall_active = true
    firewall_type   = "INGRESS"
  }
}

locals {
  # The API stores a /32 and the allow-all /0 without their prefix length. Handing it the same shape
  # keeps the plan from showing a change on every run.
  ssh_source_ip = (
    endswith(var.ssh_allowed_cidr, "/32") || endswith(var.ssh_allowed_cidr, "/0")
    ? split("/", var.ssh_allowed_cidr)[0]
    : var.ssh_allowed_cidr
  )
}

# A rule of its own rather than a `firewall` block of the server's NIC, which the provider does not
# read back and so plans to add again on every run. With the firewall active, the NIC drops every
# inbound packet no rule allows; replies to the VM's own outbound connections still pass.
resource "ionoscloud_firewall" "ssh" {
  datacenter_id    = var.datacenter_id
  server_id        = ionoscloud_server.this.id
  nic_id           = ionoscloud_server.this.primary_nic
  name             = "ssh"
  type             = "INGRESS"
  protocol         = "TCP"
  port_range_start = 22
  port_range_end   = 22
  source_ip        = local.ssh_source_ip
}
