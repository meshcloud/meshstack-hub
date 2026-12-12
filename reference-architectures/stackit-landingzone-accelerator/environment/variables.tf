variable "name" {
  type        = string
  nullable    = false
  description = "Identifier and name of the meshStack project, and name of its STACKIT project."

  validation {
    condition     = can(regex("^[a-z0-9](?:[a-z0-9-]{0,28}[a-z0-9])?$", var.name))
    error_message = "name must be 1 to 30 lowercase letters, digits and dashes, and start and end with a letter or digit."
  }
}

variable "workspace" {
  type        = string
  nullable    = false
  description = "Identifier of the workspace that ordered the environment and owns the project."
}

variable "creator" {
  type = object({
    type        = string
    identifier  = string
    displayName = string
    username    = optional(string)
    email       = optional(string)
    euid        = optional(string)
  })
  nullable    = false
  description = "Who ordered the environment. A user becomes Project Admin of the project."
}

variable "building_block_uuid" {
  type        = string
  nullable    = false
  description = "UUID of this building block, which the run purges once the environment exists."
}

variable "platform_ref" {
  type = object({
    kind = string
    uuid = string
  })
  nullable    = false
  description = "Platform of the tenant."
}

variable "landing_zone_ref" {
  type = object({
    kind = string
    name = string
  })
  nullable    = false
  description = "Landing zone of the tenant."
}

variable "project_definition_version_ref" {
  type = object({
    uuid = string
  })
  nullable    = false
  description = "Version of the STACKIT Project definition the run orders on the tenant."
}

variable "project_tags" {
  type        = map(list(string))
  nullable    = false
  description = "Tags of the meshStack project."
}

variable "project_owner_tag_key" {
  type        = string
  nullable    = false
  default     = ""
  description = "Project tag that gets the display name of the creator. Empty sets no such tag."
}
