variable "tenancy_ocid" {
  type        = string
  nullable    = false
  description = "OCID of the OCI tenancy. The user and its group live at its root."
}

variable "name" {
  type        = string
  nullable    = false
  description = "Name of the user and its group, unique in the tenancy."
}

variable "parent_compartment_ids" {
  type        = list(string)
  nullable    = false
  description = "OCIDs of every compartment the building block creates compartments in."

  validation {
    condition     = length(var.parent_compartment_ids) > 0
    error_message = "parent_compartment_ids needs at least one compartment."
  }
}

variable "email" {
  type        = string
  default     = null
  description = "Email of the user. Identity domains require one; null where the tenancy accepts users without."
}
