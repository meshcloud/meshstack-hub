variable "location" {
  type        = string
  nullable    = false
  description = "IONOS Cloud location the datacenter is created in, e.g. `de/fra` or `de/txl`."
}

variable "workspace_identifier" {
  type        = string
  nullable    = false
  description = "meshStack workspace identifier, the first part of the datacenter name."
}

variable "project_identifier" {
  type        = string
  nullable    = false
  description = "meshStack project identifier, the second part of the datacenter name."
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
