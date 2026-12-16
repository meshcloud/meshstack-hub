variable "name" {
  type        = string
  nullable    = false
  description = "Name of the cluster. Also names its node pool, `<name>-pool`."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,38}[a-z0-9]$", var.name))
    error_message = "name must be 3-40 characters of lowercase letters, digits and dashes, start with a letter and not end with a dash."
  }
}

variable "node_count" {
  type        = number
  nullable    = false
  description = "Number of worker nodes."

  validation {
    condition     = var.node_count >= 1 && var.node_count <= 10
    error_message = "node_count must be between 1 and 10."
  }
}

variable "node_cores" {
  type        = number
  nullable    = false
  description = "vCPU cores of each worker node."

  validation {
    condition     = var.node_cores >= 1 && var.node_cores <= 8
    error_message = "node_cores must be between 1 and 8."
  }
}

variable "node_ram_gb" {
  type        = number
  nullable    = false
  description = "RAM of each worker node in GiB."

  validation {
    condition     = var.node_ram_gb >= 2 && var.node_ram_gb <= 32 && floor(var.node_ram_gb) == var.node_ram_gb
    error_message = "node_ram_gb must be a whole number between 2 and 32."
  }
}

variable "datacenter_id" {
  type        = string
  nullable    = false
  description = "ID of the virtual datacenter the worker nodes run in, the platform tenant ID of the meshStack tenant."
}

variable "k8s_version" {
  type        = string
  nullable    = false
  description = "Kubernetes version the cluster and its node pool are created with, e.g. `1.35.10`. Must be one IONOS Cloud still offers. IONOS Cloud upgrades the patch level in the maintenance window."
}

variable "node_storage_gb" {
  type        = number
  default     = 20
  nullable    = false
  description = "Size of each worker node's SSD in GB."
}

variable "maintenance_window" {
  type = object({
    day_of_the_week = string
    time            = string
  })
  default = {
    day_of_the_week = "Sunday"
    time            = "03:00:00Z"
  }
  nullable    = false
  description = "When IONOS Cloud may upgrade the cluster and its node pool, e.g. `03:00:00Z` on `Sunday`."
}
