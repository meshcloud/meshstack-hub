variable "name" {
  type        = string
  nullable    = false
  description = "Name of the VM, reused for its LAN, NIC and boot volume, and as its hostname."

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.name))
    error_message = "Name must be a valid hostname: lowercase letters, digits and dashes, at most 63 characters, not starting or ending with a dash."
  }
}

variable "cores" {
  type        = number
  nullable    = false
  description = "Number of vCPUs of the VM."

  validation {
    condition     = var.cores >= 1 && floor(var.cores) == var.cores
    error_message = "Cores must be a whole number of at least 1."
  }
}

variable "ram_gb" {
  type        = number
  nullable    = false
  description = "RAM of the VM in GB."

  validation {
    condition     = var.ram_gb >= 1 && floor(var.ram_gb) == var.ram_gb
    error_message = "RAM must be a whole number of GB, at least 1."
  }
}

variable "ssh_allowed_cidr" {
  type        = string
  nullable    = false
  description = "CIDR allowed to reach the VM on TCP 22. Narrow it to an office range; 0.0.0.0/0 exposes SSH to the internet."

  validation {
    # The network address itself, so the value matches what the API stores, e.g. not 203.0.113.7/24.
    condition     = !strcontains(var.ssh_allowed_cidr, ":") && try(cidrsubnet(var.ssh_allowed_cidr, 0, 0) == var.ssh_allowed_cidr, false)
    error_message = "ssh_allowed_cidr must be an IPv4 network in CIDR notation such as 203.0.113.0/24 or 203.0.113.7/32."
  }
}

variable "cloud_init" {
  type        = string
  default     = null
  description = "Optional personal cloud-init (`#cloud-config` or a shell script) applied on first boot. Null boots the image unmodified."
}

variable "image_alias" {
  type        = string
  nullable    = false
  description = "IONOS image alias the VM boots from, e.g. `ubuntu:24.04`."
}

variable "disk_size_gb" {
  type        = number
  nullable    = false
  description = "Size of the VM boot volume in GB."
}

variable "server_type" {
  type        = string
  nullable    = false
  description = "IONOS server type: `VCPU` (shared vCPUs) or `ENTERPRISE` (dedicated cores)."

  validation {
    condition     = contains(["VCPU", "ENTERPRISE"], var.server_type)
    error_message = "server_type must be VCPU or ENTERPRISE; CUBE servers come in fixed templates and take no cores or RAM."
  }
}

variable "ssh_username" {
  type        = string
  nullable    = false
  description = "Login user the IONOS image puts the SSH key on, reported in the SSH command output."
}

variable "datacenter_id" {
  type        = string
  nullable    = false
  description = "IONOS datacenter the VM is created in, the platform tenant ID of the meshStack tenant."
}
