variable "bucket_name" {
  type        = string
  default     = null
  description = "Bucket name. Null derives one from the project description and a random suffix."

  validation {
    condition     = var.bucket_name == null || can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be 3-63 characters of lowercase letters, digits and hyphens, starting and ending with a letter or digit."
  }
}

variable "enable_versioning" {
  type        = bool
  nullable    = false
  description = "Keep previous versions of overwritten and deleted objects."
}

variable "region" {
  type        = string
  nullable    = false
  description = "OVHcloud Object Storage region in upper case, e.g. `GRA` or `EU-WEST-PAR`."

  validation {
    condition     = var.region == upper(var.region)
    error_message = "region must be upper case, e.g. GRA."
  }
}

variable "endpoint" {
  type        = string
  nullable    = false
  description = "OVHcloud API endpoint, e.g. `ovh-eu`."
}

variable "project_id" {
  type        = string
  nullable    = false
  description = "ID of the OVHcloud Public Cloud project this building block is ordered on."
}

variable "check_empty" {
  type        = bool
  default     = false
  nullable    = false
  description = "Fail when the bucket still holds objects. Set by prerun.sh on DESTROY only."
}
