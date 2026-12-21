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

variable "project_identifier" {
  type        = string
  default     = null
  description = "Identifier for the project created inside the new workspace. Null creates no project, tenant or project role binding; setting or clearing it later creates or destroys them, and the workspace stays."
}

variable "project_display_name" {
  type        = string
  default     = null
  description = "Display name for the project. Null uses `project_identifier`."
}

variable "workspace_tags" {
  type        = map(list(string))
  default     = null
  description = "Tags set on the workspace on top of `tags.workspace`, overriding a key both set. The expiry tag cannot be overridden."
}

variable "platform_builder_access_enabled" {
  type        = bool
  nullable    = false
  description = "Lets the workspace open the platform builder in meshPanel."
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
  nullable    = false
  description = "Reference (by uuid) to the meshPlatform the tenant is created on."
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
  nullable    = false
  description = "Reference to the landing zone the tenant is placed in."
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

variable "purge_workspace_contents_on_expiry" {
  type        = bool
  nullable    = false
  description = "Before the workspace is destroyed, delete what else it holds or owns: building blocks, tenants, projects, building block definitions, landing zones, platforms, integrations and building block runners. See purge-workspace-contents.sh."
}
