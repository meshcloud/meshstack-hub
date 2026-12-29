variable "tenancy_ocid" {
  type        = string
  nullable    = false
  description = "OCID of the OCI tenancy. The IAM groups of every compartment live at its root."
}

variable "region" {
  type        = string
  nullable    = false
  description = "OCI region the console link of the compartment opens, e.g. `eu-frankfurt-1`."
}

variable "compartment_name_prefix" {
  type        = string
  nullable    = false
  description = "Prefix of the compartment name, which is `<prefix>-<workspace>-<project>`."

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9_.-]{0,29}$", var.compartment_name_prefix))
    error_message = "compartment_name_prefix must be 1-30 letters, digits, dots, dashes or underscores."
  }
}

variable "parent_compartments" {
  type = map(object({
    compartment_id = string
    environments   = optional(map(string), {})
  }))
  nullable    = false
  description = <<-EOT
  Parent compartment per meshStack landing zone, keyed by the landing zone identifier.
  `compartment_id`: where the compartments of the landing zone's projects go.
  `environments`: per lowercase value of the project's environment tag, a compartment that replaces
  `compartment_id` for the projects carrying it.
  EOT
}

variable "landing_zone" {
  type        = string
  nullable    = false
  description = "Identifier of the landing zone of the tenant the compartment is created for."

  validation {
    condition     = contains(keys(var.parent_compartments), var.landing_zone)
    error_message = "Landing zone ${var.landing_zone} has no entry in parent_compartments of the building block definition."
  }
}

variable "environment" {
  # meshStack sends a TAG input as a JSON array of strings; a tag with no value resolves to null.
  type        = list(string)
  default     = null
  description = "Values of the project's environment tag. Only the first one counts."
}

variable "workspace_identifier" {
  type        = string
  nullable    = false
  description = "Part of the compartment name after the prefix."
}

variable "project_identifier" {
  type        = string
  nullable    = false
  description = "Last part of the compartment name."
}

variable "users" {
  type = list(object({
    meshIdentifier = string
    username       = string
    firstName      = string
    lastName       = string
    email          = string
    euid           = string
    roles          = list(string)
  }))
  nullable    = false
  description = "Project users with role assignments from meshStack."
}
