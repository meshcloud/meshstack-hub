variable "ionos_username" {
  type        = string
  description = "Username of a contract administrator, which the building block signs in as. Two-factor authentication must be off for it."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  description = "Password of `ionos_username`."
}

variable "meshstack" {
  type = object({
    owning_workspace_identifier = string
  })
  description = "Shared meshStack context, see docs."
}

variable "hub" {
  type = object({
    git_ref   = optional(string, "main")
    bbd_draft = optional(bool, true)
  })
  const = true
  default = {
    git_ref   = "main"
    bbd_draft = true
  }
  description = <<-EOT
  `git_ref`: Hub release reference. Set to a tag (e.g. 'v1.2.3') or branch or commit sha of meshcloud/meshstack-hub repo.
  `bbd_draft`: If true, allows changing the building block definition for upgrading dependent building blocks.
  EOT
}

output "platform_ref" {
  description = "Reference to the meshPlatform this integration creates."
  value       = module.datacenter.platform_ref
}

output "landingzone_ref" {
  description = "Reference to the default landing zone."
  value       = module.datacenter.landingzone_ref
}

# The platform, its landing zone and the datacenter building block definition all come from one
# module: every IONOS Cloud project in meshStack is a virtual datacenter.
module "datacenter" {
  source = "github.com/meshcloud/meshstack-hub//modules/ionos/datacenter?ref=${var.hub.git_ref}"

  ionos_username             = var.ionos_username
  ionos_password             = var.ionos_password
  ionos_platform_type_create = true

  meshstack = var.meshstack
  hub       = var.hub
}

terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.28.1"
    }
  }
}
