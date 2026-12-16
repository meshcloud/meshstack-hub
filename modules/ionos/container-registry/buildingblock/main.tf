# The registry belongs to the contract, not to the tenant's datacenter, so the building block takes
# no datacenter id.
resource "ionoscloud_container_registry" "this" {
  name     = var.registry_name
  location = var.location

  features {
    vulnerability_scanning = var.vulnerability_scanning
  }
}

# One token for pipelines and workloads alike. It never expires; rotate it by replacing it.
resource "ionoscloud_container_registry_token" "this" {
  registry_id = ionoscloud_container_registry.this.id
  name        = "meshstack"

  scopes {
    type    = "repository"
    name    = "*"
    actions = ["pull", "push"]
  }
}
