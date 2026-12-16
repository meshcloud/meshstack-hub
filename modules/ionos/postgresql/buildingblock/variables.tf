variable "name" {
  type        = string
  nullable    = false
  description = "Name of the cluster, and of the LAN the building block creates for it."

  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", var.name))
    error_message = "The name is at most 63 lowercase letters, digits and hyphens, and starts and ends with a letter or digit."
  }
}

variable "cores" {
  type        = number
  nullable    = false
  description = "CPU cores of the database server."

  validation {
    condition     = var.cores >= 1 && var.cores <= 16 && floor(var.cores) == var.cores
    error_message = "cores is a whole number from 1 to 16, the default contract quota."
  }
}

variable "ram" {
  type        = number
  nullable    = false
  description = "Memory of the database server in GB."

  validation {
    condition     = var.ram >= 4 && var.ram <= 32 && floor(var.ram) == var.ram
    error_message = "ram is a whole number of GB from 4 to 32, the default contract quota."
  }
}

variable "storage_size" {
  type        = number
  nullable    = false
  description = "SSD Premium storage of the database server in GB. Can grow, never shrink."

  validation {
    condition     = var.storage_size >= 10 && var.storage_size <= 1500 && floor(var.storage_size) == var.storage_size
    error_message = "storage_size is a whole number of GB from 10 to 1500."
  }
}

variable "database_name" {
  type        = string
  nullable    = false
  description = "Name of the database the cluster is created with."

  validation {
    condition     = can(regex("^[a-z_][a-z0-9_]{0,62}$", var.database_name)) && !contains(["postgres", "template0", "template1"], var.database_name)
    error_message = "The database name is at most 63 lowercase letters, digits and underscores, starts with a letter or underscore, and is not postgres, template0 or template1."
  }
}

variable "admin_username" {
  type        = string
  nullable    = false
  description = "Name of the user the cluster is created with, who owns the database."

  validation {
    condition     = can(regex("^[a-z_][a-z0-9_]{0,62}$", var.admin_username)) && !contains(["postgres", "admin", "standby"], var.admin_username)
    error_message = "The username is at most 63 lowercase letters, digits and underscores, starts with a letter or underscore, and is not one IONOS reserves: postgres, admin or standby."
  }
}

variable "backup_retention_days" {
  type        = number
  nullable    = false
  description = "Number of days IONOS keeps the backups."

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 365
    error_message = "IONOS keeps backups for 1 to 365 days."
  }
}

variable "lan_id" {
  type        = string
  default     = null
  description = "ID of an existing private LAN in the datacenter to connect the cluster to, for example the LAN of the servers that use it. Null creates a private LAN for the cluster."
}

variable "ip_address" {
  type        = string
  default     = null
  description = "IP address and prefix length of the cluster in the LAN, such as `192.168.1.2/24`. Required with `lan_id`: in a LAN whose servers take their IPs from the IONOS DHCP, it is an address from x.x.x.2 to x.x.x.10 of that LAN's /24, which the DHCP never hands out. Null, which needs a LAN of its own, takes `192.168.1.2/24`."

  validation {
    condition     = var.ip_address == null || can(cidrnetmask(var.ip_address))
    error_message = "ip_address is an IPv4 address with prefix length, such as 192.168.1.2/24."
  }

  validation {
    condition     = var.ip_address != null || var.lan_id == null
    error_message = "With lan_id, set ip_address to a free address in that LAN's subnet."
  }
}

variable "postgres_version" {
  type        = string
  nullable    = false
  description = "PostgreSQL major version."

  validation {
    condition     = contains(["15", "16", "17", "18"], var.postgres_version)
    error_message = "IONOS creates clusters of PostgreSQL 15, 16, 17 and 18; 14 can no longer be created."
  }
}

variable "backup_location" {
  type        = string
  nullable    = false
  description = "IONOS Object Storage region the backups are stored in, for example `eu-central-4` (Frankfurt) or `eu-central-3` (Berlin)."
}

variable "datacenter_id" {
  type        = string
  nullable    = false
  description = "ID of the datacenter the cluster is connected to, the meshStack tenant's platform tenant ID. The cluster is created in its location."
}
