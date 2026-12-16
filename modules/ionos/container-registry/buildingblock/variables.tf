variable "registry_name" {
  type        = string
  nullable    = false
  description = "Name of the registry, which is also the first label of its host name and therefore unique across IONOS Cloud."

  # The API's own pattern, verified against POST /containerregistries/registries.
  validation {
    condition     = can(regex("^[a-z][-a-z0-9]{1,61}[a-z0-9]$", var.registry_name))
    error_message = "registry_name must be 3 to 63 characters of lowercase letters, digits and dashes, start with a letter and not end with a dash."
  }
}

variable "vulnerability_scanning" {
  type        = bool
  nullable    = false
  description = "Scan pushed images for vulnerabilities, which IONOS Cloud charges extra for."
}

variable "location" {
  type        = string
  nullable    = false
  description = "IONOS Cloud location of the registry. `de/fra` is the only one the container registry offers."
}
