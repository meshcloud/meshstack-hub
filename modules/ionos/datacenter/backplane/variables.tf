variable "service_user_email" {
  type        = string
  nullable    = false
  description = "Email address of the IONOS Cloud user the building blocks authenticate as. Pick one that is never needed for anything else: a deleted IONOS Cloud user keeps its email reserved."
}

variable "service_user_first_name" {
  type        = string
  default     = "meshStack"
  nullable    = false
  description = "First name of the service user, shown in the user list of the contract."
}

variable "service_user_last_name" {
  type        = string
  default     = "Building Blocks"
  nullable    = false
  description = "Last name of the service user, shown in the user list of the contract."
}
