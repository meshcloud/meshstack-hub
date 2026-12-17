variable "location" {
  type        = string
  nullable    = false
  description = "IONOS Cloud location the datacenter is created in, e.g. `de/fra` or `de/txl`."
}

variable "datacenter_name_prefix" {
  type        = string
  nullable    = false
  default     = ""
  description = "Prefix of the datacenter name, e.g. to tell apart the datacenters of several meshStack instances in one contract. Empty for none."
}

variable "service_group_ids" {
  type        = list(string)
  nullable    = false
  description = "IONOS Cloud groups the datacenter is also shared with, with edit privilege, so that service building blocks can sign in as a user who is no administrator."
}

variable "workspace_identifier" {
  type        = string
  nullable    = false
  description = "meshStack workspace identifier, the part of the datacenter name after the prefix."
}

variable "project_identifier" {
  type        = string
  nullable    = false
  description = "meshStack project identifier, the last part of the datacenter name."
}

variable "users" {
  description = "Project users and their meshStack roles. The pre-run script creates every one that doesn't exist in IONOS Cloud yet."
  type = list(object({
    meshIdentifier = string
    username       = string
    firstName      = string
    lastName       = string
    email          = string
    euid           = string
    roles          = list(string)
  }))
  nullable = false
}
