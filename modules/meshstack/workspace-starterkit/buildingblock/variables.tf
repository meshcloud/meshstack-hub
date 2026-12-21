variable "workspace_identifier" {
  type        = string
  nullable    = false
  description = "Identifier for the new meshStack workspace."
}

variable "workspace_display_name" {
  type        = string
  nullable    = false
  description = "Display name for the new workspace."
}

variable "workspace_expiry_tag_key" {
  type        = string
  nullable    = false
  description = "Tag key the computed expiry date is written under on the new workspace."
}

variable "workspace_ttl_days" {
  type        = number
  default     = null
  description = "Number of days after this building block first creates the workspace before it, the payment method, the project and the tenant are destroyed. The module tracks the creation date itself (see time_static.created in main.tf) — this input is a duration, not a date, so raising it later moves the expiry date. Leave it unset to switch expiry tracking off: the workspace, payment method and owner binding then get no expiry date and nothing is ever torn down."
}

variable "workspace_owner_username" {
  type        = string
  nullable    = false
  description = "Username granted `workspace_role_name` on the new workspace and `project_role_name` on the new project — one owner for both."
}

variable "workspace_role_name" {
  type        = string
  nullable    = false
  description = "meshStack workspace role granted to `workspace_owner_username`."
}

variable "payment_method_amount" {
  type        = number
  nullable    = false
  description = "Budget amount for the payment method."
}

variable "project" {
  type = object({
    identifier   = string
    display_name = optional(string)
  })
  default     = null
  description = "Project created inside the new workspace, with a tenant and the owner's project role. Null creates none; setting it later, or setting it to null, creates or destroys them, and the workspace stays. Leaving the input out of an update keeps the old value. `display_name` falls back to `identifier`."
}

variable "workspace_options" {
  type = object({
    platform_builder_access = optional(bool, false)
    tags                    = optional(map(list(string)), {})
    destroy_contents        = optional(bool, false)
  })
  nullable    = false
  default     = {}
  description = <<-EOT
  `platform_builder_access`: lets the workspace open the platform builder in meshPanel.
  `tags`: set on the workspace on top of `tags.workspace`, overriding a key both set. The expiry tag cannot be overridden.
  `destroy_contents`: before the workspace is destroyed, delete what else it holds or owns, see destroy-workspace-contents.sh.
  EOT
}

variable "project_role_name" {
  type        = string
  nullable    = false
  description = "meshStack project role granted to `workspace_owner_username`."
}

variable "platform_ref" {
  type = object({
    uuid = string
    kind = optional(string, "meshPlatform")
  })
  default     = null
  description = "Reference (by uuid) to the meshPlatform the tenant is created on. Null, together with `landing_zone_ref`, means the block never creates a project."
}

variable "tenant_building_block" {
  type = object({
    definition_version_ref = object({ uuid = string })
    display_name           = string
  })
  default     = null
  description = "Building block ordered on the tenant. Null orders none."
}

variable "landing_zone_ref" {
  type = object({
    name = string
    kind = optional(string, "meshLandingZone")
  })
  default     = null
  description = "Reference to the landing zone the tenant is placed in. Null together with `platform_ref`."
}

variable "tags" {
  type = object({
    workspace      = map(list(string))
    payment_method = map(list(string))
    project        = map(list(string))
  })
  nullable    = false
  description = "Additional tags merged onto the workspace (alongside the expiry tag, if `workspace_ttl_days` is set), the payment method and the project."
}

