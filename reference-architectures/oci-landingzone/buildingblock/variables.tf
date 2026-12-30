variable "platform_identifier" {
  type        = string
  nullable    = false
  description = "Identifier of the OCI platform created in meshStack (lowercase letters, digits and dashes only). Also prefixes every compartment this landing zone creates."

  validation {
    condition     = can(regex("^[a-z0-9-]{1,30}$", var.platform_identifier))
    error_message = "platform_identifier must be 1-30 lowercase letters, digits, or dashes."
  }
}

variable "platform_type" {
  type        = string
  nullable    = false
  description = "Name of the meshStack platform type the platform is registered as: uppercase letters, digits and dashes. It is unique across the meshStack instance, so a second landing zone in the same instance needs another one, unless it reuses this one with `platform_type_create` false."

  validation {
    condition     = can(regex("^[A-Z0-9-]{1,30}$", var.platform_type))
    error_message = "platform_type must be 1-30 uppercase letters, digits, or dashes."
  }
}

variable "platform_type_create" {
  type        = bool
  nullable    = false
  description = "Create the platform type `platform_type`. False reuses one that already exists in the meshStack instance, since meshPanel cannot delete a platform type."
}

variable "oci_tenancy_ocid" {
  type        = string
  nullable    = false
  description = "OCID of the OCI tenancy."
}

variable "oci_region" {
  type        = string
  nullable    = false
  description = "OCI home region of the tenancy, where IAM changes are made, e.g. `eu-frankfurt-1`."
}

variable "oci_user_ocid" {
  type        = string
  nullable    = false
  description = "OCID of the OCI user this run signs in as. It creates compartments below `root_compartment_id` and the backplane user, group and policy at the tenancy root."
}

variable "oci_fingerprint" {
  type        = string
  nullable    = false
  description = "Fingerprint of the API key of `oci_user_ocid`."
}

variable "oci_private_key" {
  type        = string
  sensitive   = true
  ephemeral   = true
  nullable    = false
  description = "PEM private key of the API key of `oci_user_ocid`."
}

variable "root_compartment_id" {
  type        = string
  nullable    = false
  description = "OCID of the compartment the landing zone compartments are created in. The tenancy OCID for its root compartment."
}

variable "backplane_email" {
  type        = string
  nullable    = false
  description = "Email of the OCI user the compartment building blocks sign in as. Identity domains require one; mail to it should reach the platform team."
}

variable "environments" {
  type        = list(string)
  nullable    = false
  description = "Environments of the Cloud-Native landing zone. Each gets a compartment, and a project's environment tag picks it."

  validation {
    condition     = length(var.environments) > 0 && alltrue([for e in var.environments : can(regex("^[a-z0-9-]{1,20}$", e))])
    error_message = "environments needs at least one entry of 1-20 lowercase letters, digits, or dashes."
  }
}

variable "environment_tag_key" {
  type        = string
  nullable    = false
  description = "Key of the meshStack project tag whose first value picks the Cloud-Native environment."
}

variable "audit_retention_days" {
  type        = number
  default     = null
  description = "Days OCI keeps the audit log of the whole tenancy, 90 to 365. Null leaves the tenancy's setting alone."

  validation {
    condition     = var.audit_retention_days == null || (var.audit_retention_days >= 90 && var.audit_retention_days <= 365)
    error_message = "audit_retention_days must be between 90 and 365."
  }
}

variable "identity_provider" {
  type = object({
    name              = optional(string, "company-idp")
    saml_metadata_url = optional(string)
  })
  default     = null
  description = "Company SAML identity provider federated into the tenancy's default identity domain, as the flat object the meshPanel form produces. Null, or no metadata URL, skips federation."
}

variable "tags" {
  type = object({
    landingzone    = optional(list(object({ key = string, values = list(string) })), [])
    building_block = optional(list(object({ key = string, values = list(string) })), [])
  })
  nullable    = false
  description = <<-EOT
  Tags forwarded to the nested OCI integration, each map built in the meshPanel form as a list of {key, values} entries.
  `landingzone` tags are applied to the created landing zones.
  `building_block` tags are applied to the compartment building block definition.
  EOT
}

variable "use_global_location" {
  type        = bool
  nullable    = false
  description = "Use the global location instead of creating a dedicated location for this platform."
}

variable "runner_ref" {
  type = object({
    kind = optional(string)
    uuid = optional(string)
  })
  nullable    = false
  description = "Runner to use for the definition created by this building block. Set to `{}` to use the default shared runner."
}

variable "workspace" {
  type        = string
  nullable    = false
  description = "Identifier of the meshStack workspace that will own the created platform, location and landing zones."
}

variable "hub" {
  type = object({
    git_ref   = optional(string, "main")
    bbd_draft = optional(bool, true)
  })
  const   = true
  default = { git_ref = "main", bbd_draft = true }

  description = <<-EOT
  `git_ref`: meshstack-hub reference used to source the nested OCI integration. `const` so it can be interpolated into the module source at init time.
  `bbd_draft`: Forwarded as-is to the nested integration's own `hub.bbd_draft`, so its building block definition draft state tracks this building block's own release state.
  EOT
}
