variable "bucket_name" {
  type        = string
  nullable    = false
  description = "Name of the bucket, unique across all IONOS Object Storage."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be 3-63 lowercase letters, digits and hyphens, starting and ending with a letter or digit."
  }
}

variable "region" {
  type        = string
  nullable    = false
  description = "Contract-owned IONOS Object Storage region of the bucket: `eu-central-4` (Frankfurt), `eu-central-3` (Berlin) or `us-central-1` (Lenexa)."

  validation {
    condition     = contains(["eu-central-4", "eu-central-3", "us-central-1"], var.region)
    error_message = "region must be a contract-owned region: eu-central-4, eu-central-3 or us-central-1."
  }
}

variable "admin_s3_access_key" {
  type        = string
  nullable    = false
  sensitive   = true
  ephemeral   = true
  description = "S3 key ID of a contract administrator, which creates the bucket and its policy."
}

variable "admin_s3_secret_key" {
  type        = string
  nullable    = false
  sensitive   = true
  ephemeral   = true
  description = "Secret of `admin_s3_access_key`."
}

variable "users" {
  description = "Project users and their meshStack roles. `admin` and `user` get read and write access to the bucket, `reader` read access."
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
