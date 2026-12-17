variable "platform_identifier" {
  type        = string
  nullable    = false
  description = "Identifier for the IONOS Cloud platform created in meshStack (lowercase letters, digits and dashes only)."

  validation {
    condition     = can(regex("^[a-z0-9-]{1,30}$", var.platform_identifier))
    error_message = "platform_identifier must be 1-30 lowercase letters, digits, or dashes."
  }
}

variable "platform_type" {
  type        = string
  nullable    = false
  description = "Name of the meshStack platform type the platform is registered as: uppercase letters, digits and dashes. It is unique across the meshStack instance, so a second landing zone in the same instance needs another one, unless it reuses this one with `platform_type_create` false."

  validation {
    condition     = can(regex("^[A-Z0-9-]{1,30}$", var.platform_type))
    error_message = "platform_type must be 1-30 uppercase letters, digits, or dashes."
  }
}

variable "platform_type_create" {
  type        = bool
  nullable    = false
  description = "Create the platform type `platform_type`. False reuses one that already exists in the meshStack instance, since meshPanel cannot delete a platform type."
}

variable "ionos_username" {
  type        = string
  nullable    = false
  description = "Username of a contract administrator. This run checks the credentials, and the datacenter building blocks sign in with them."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Password of `ionos_username`. Two-factor authentication must be off for the administrator, or the API rejects it."
}

variable "ionos_location" {
  type        = string
  nullable    = false
  description = "IONOS Cloud location datacenters are created in, e.g. `de/fra`."
}

variable "datacenter_name_prefix" {
  type        = string
  default     = ""
  nullable    = false
  description = "Prefix of every datacenter name, which is `<prefix>-<workspace>-<project>`. Tells apart the datacenters of several meshStack instances in one contract. Empty for none."
}

variable "ionos_user_force_sec_auth" {
  type        = bool
  nullable    = false
  description = "Require two-factor authentication from the IONOS Cloud users the datacenter building blocks create."
}

variable "services" {
  type        = list(string)
  nullable    = false
  description = "Service building block definitions to register for application teams on the landing zone, by their labels in `local.services`."

  validation {
    condition     = alltrue([for s in var.services : contains(values(local.services), s)])
    error_message = "services may only contain: ${join("; ", values(local.services))}."
  }
}

variable "tags" {
  type = object({
    landingzone    = optional(list(object({ key = string, values = list(string) })), [])
    building_block = optional(list(object({ key = string, values = list(string) })), [])
  })
  nullable    = false
  description = <<-EOT
  Tags forwarded to the nested IONOS Cloud integration, each map built in the meshPanel form as a list of {key, values} entries.
  `landingzone` tags are applied to the created landing zone.
  `building_block` tags are applied to the datacenter building block definition.
  EOT
}

variable "use_global_location" {
  type        = bool
  nullable    = false
  description = "Use the global location instead of creating a dedicated location for this platform."
}

variable "runner_ref" {
  type = object({
    kind = optional(string)
    uuid = optional(string)
  })
  nullable    = false
  description = "Runner to use for the definition created by this building block. Set to `{}` to use the default shared runner."
}

variable "workspace" {
  type        = string
  nullable    = false
  description = "Identifier of the meshStack workspace that will own the created platform, location and landing zone."
}

variable "hub" {
  type = object({
    git_ref   = optional(string, "main")
    bbd_draft = optional(bool, true)
  })
  const   = true
  default = { git_ref = "main", bbd_draft = true }

  description = <<-EOT
  `git_ref`: meshstack-hub reference used to source the nested IONOS Cloud integration. `const` so it can be interpolated into the module source at init time.
  `bbd_draft`: Forwarded as-is to the nested integration's own `hub.bbd_draft`, so its building block definition draft state tracks this building block's own release state.
  EOT
}
