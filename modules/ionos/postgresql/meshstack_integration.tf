variable "bbd_display_name" {
  type        = string
  default     = null
  description = "Overrides the name of the marketplace entry application teams see in the catalog."
}

variable "bbd_description" {
  type        = string
  default     = null
  description = "Overrides the one-line description shown next to the marketplace entry."
}

variable "bbd_readme" {
  type        = string
  default     = null
  description = "Overrides the markdown readme shown in the marketplace before ordering."
}

variable "ionos_username" {
  type        = string
  description = "Username of the IONOS Cloud user the building block signs in as, with the privilege to manage DBaaS and edit access to the tenants' datacenters, for example a contract administrator. Two-factor authentication must be off for it, or the API rejects its password."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  description = "Password of `ionos_username`."
}

variable "ionos_postgres_version" {
  type        = string
  default     = "17"
  description = "PostgreSQL major version of every cluster: 15, 16, 17 or 18. IONOS recommends 17 and 18 for production."
}

variable "ionos_backup_location" {
  type        = string
  default     = "eu-central-4"
  description = "IONOS Object Storage region the clusters' backups are stored in: `eu-central-4` (Frankfurt), `eu-central-3` (Berlin) or `us-central-1` (Lenexa)."
}

variable "ionos_platform_type" {
  type        = string
  default     = "IONOS"
  description = "Name of the custom meshStack platform type the IONOS Cloud platform is registered as, the default of `meshstack.supported_platforms`."
}

variable "meshstack" {
  type = object({
    owning_workspace_identifier = string
    tags                        = optional(map(list(string)), {})
    runner_ref = optional(object({
      kind = string
      uuid = string
    }))
    supported_platforms = optional(list(object({
      kind = optional(string)
      name = optional(string)
      uuid = optional(string)
    })))
  })
  description = "Shared meshStack context, see docs."
}

variable "hub" {
  type = object({
    git_ref   = optional(string, "main")
    bbd_draft = optional(bool, true)
  })
  const = true
  default = {
    git_ref   = "main"
    bbd_draft = true
  }
  description = <<-EOT
  `git_ref`: Hub release reference. Set to a tag (e.g. 'v1.2.3') or branch or commit sha of the meshstack-hub repo.
  `bbd_draft`: If true, the building block definition version is kept in draft mode.
  EOT
}

output "building_block_definition" {
  description = "BBD is consumed in building block compositions."
  value = {
    uuid        = meshstack_building_block_definition.this.metadata.uuid
    version_ref = var.hub.bbd_draft ? meshstack_building_block_definition.this.version_latest : meshstack_building_block_definition.this.version_latest_release
  }
}

resource "meshstack_building_block_definition" "this" {
  metadata = {
    owned_by_workspace = var.meshstack.owning_workspace_identifier
    tags               = var.meshstack.tags
  }

  spec = {
    display_name        = coalesce(var.bbd_display_name, "IONOS Cloud PostgreSQL")
    symbol              = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/ionos/postgresql/buildingblock/logo.png"
    description         = coalesce(var.bbd_description, "Provisions a managed PostgreSQL cluster in your IONOS Cloud datacenter, reachable only from your servers' private LAN.")
    support_url         = "https://docs.ionos.com/cloud/databases/postgresql"
    target_type         = "TENANT_LEVEL"
    run_transparency    = true
    supported_platforms = coalesce(var.meshstack.supported_platforms, [{ kind = null, name = var.ionos_platform_type, uuid = null }])

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    This building block creates a managed PostgreSQL cluster (IONOS DBaaS) for your IONOS Cloud
    datacenter. IONOS runs the server, patches it and takes the backups. The cluster has a single
    node and is connected to a private LAN of your datacenter. It has no public endpoint: only
    servers with a NIC in that LAN reach it.

    Creating a cluster takes about 6 minutes, deleting it about 3; IONOS allows up to 30 for either.

    ## 🎯 When to use it

    Use this building block when you:
    - need a relational database for an application that runs on servers in your datacenter
    - want backups and patching handled by IONOS instead of running a database server yourself

    ## 💡 Usage examples

    **Example 1: A database for a new service**
    A team orders a cluster with the smallest size. It creates a private LAN for the database, and
    the team adds a NIC in that LAN with a fixed IP such as `192.168.1.20` to the server that runs
    the service. The service connects with the host, database, user and password from the outputs.

    **Example 2: A database next to existing servers**
    A team whose servers already share a private LAN orders the cluster with that LAN's ID and a
    free address from `x.x.x.2` to `x.x.x.10` of the LAN's /24, which the IONOS DHCP never hands
    out. The servers reach the database without any change.

    ## 🔌 Connecting

    The summary shows the host name, which resolves to the cluster's private IP, and the
    database and user. Connections use TLS with a Let's Encrypt certificate for the host name;
    clients must support `SCRAM-SHA-256`, and with libpq 16 or later
    `sslmode=verify-full sslrootcert=system` checks the certificate. The user owns the database
    but is no superuser.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Provide the datacenter and the credentials the cluster is created with | ✅ | ❌ |
    | Run the database server, patch it and take backups (IONOS) | ✅ | ❌ |
    | Choose size, LAN, database and user name | ❌ | ✅ |
    | Connect servers to the LAN and keep the password safe | ❌ | ✅ |
    | Schema, migrations, further users and query performance | ❌ | ✅ |
    | Restore data from backups when needed | ❌ | ✅ |
    EOT
    ))
  }

  version_spec = {
    draft         = var.hub.bbd_draft
    deletion_mode = "DELETE"
    runner_ref    = var.meshstack.runner_ref

    implementation = {
      terraform = {
        terraform_version              = "~> 1.12"
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "modules/ionos/postgresql/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
        pre_run_script                 = <<-SH
          exec bash ./prerun.sh "$@"
        SH
      }
    }

    inputs = {
      name = {
        display_name                   = "Name"
        description                    = "Name of the cluster, and of the LAN created for it."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        value_validation_regex         = "^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$"
        validation_regex_error_message = "At most 63 lowercase letters, digits and hyphens, starting and ending with a letter or digit."
        display_order                  = 1
      }

      cores = {
        display_name           = "CPU Cores"
        description            = "CPU cores of the database server, 1 to 16."
        type                   = "INTEGER"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(1)
        updateable_by_consumer = true
        display_order          = 2
      }

      ram = {
        display_name           = "Memory (GB)"
        description            = "Memory of the database server in GB, 4 to 32."
        type                   = "INTEGER"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(4)
        updateable_by_consumer = true
        display_order          = 3
      }

      storage_size = {
        display_name           = "Storage (GB)"
        description            = "SSD storage in GB, from 10. It can grow later, but not shrink."
        type                   = "INTEGER"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(10)
        updateable_by_consumer = true
        display_order          = 4
      }

      database_name = {
        display_name                   = "Database"
        description                    = "Name of the database the cluster is created with."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        default_value                  = jsonencode("app")
        value_validation_regex         = "^[a-z_][a-z0-9_]{0,62}$"
        validation_regex_error_message = "At most 63 lowercase letters, digits and underscores, starting with a letter or underscore."
        display_order                  = 5
      }

      admin_username = {
        display_name                   = "User"
        description                    = "Name of the user that owns the database. Not postgres, admin or standby."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        default_value                  = jsonencode("app_admin")
        value_validation_regex         = "^[a-z_][a-z0-9_]{0,62}$"
        validation_regex_error_message = "At most 63 lowercase letters, digits and underscores, starting with a letter or underscore."
        display_order                  = 6
      }

      backup_retention_days = {
        display_name           = "Backup Retention (days)"
        description            = "Number of days IONOS keeps backups, 1 to 365."
        type                   = "INTEGER"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(7)
        updateable_by_consumer = true
        display_order          = 7
      }

      lan_id = {
        display_name    = "LAN ID"
        description     = "ID of an existing private LAN in your datacenter to connect the cluster to, for example that of your servers. Leave it empty to create a private LAN for the cluster."
        type            = "STRING"
        assignment_type = "USER_INPUT"
        is_optional     = true
        display_order   = 8
      }

      ip_address = {
        display_name                   = "IP Address"
        description                    = "IP address and prefix length of the cluster in the LAN, required with a LAN ID. In a LAN whose servers take their IPs from the IONOS DHCP, use x.x.x.2 to x.x.x.10 of the /24 their IPs are in. Leave it empty with a new LAN for 192.168.1.2/24."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        is_optional                    = true
        value_validation_regex         = "^([0-9]{1,3}\\.){3}[0-9]{1,3}/[0-9]{1,2}$"
        validation_regex_error_message = "An IPv4 address with prefix length, such as 192.168.1.2/24."
        display_order                  = 9
      }

      postgres_version = {
        display_name    = "PostgreSQL Version"
        description     = "PostgreSQL major version of the cluster."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_postgres_version)
        display_order   = 10
      }

      backup_location = {
        display_name    = "Backup Location"
        description     = "IONOS Object Storage region the backups are stored in."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_backup_location)
        display_order   = 11
      }

      datacenter_id = {
        display_name    = "Datacenter ID"
        description     = "Datacenter the cluster is connected to."
        type            = "STRING"
        assignment_type = "PLATFORM_TENANT_ID"
        display_order   = 12
      }

      # A password rather than an API token, which expires after a year at most. The pre-run script
      # turns it into a token of three hours per run, because the DBaaS API accepts no password.
      IONOS_USERNAME = {
        display_name    = "IONOS Username"
        description     = "IONOS Cloud user the building block signs in as."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.ionos_username)
      }

      IONOS_PASSWORD = {
        display_name    = "IONOS Password"
        description     = "Password of the IONOS Cloud user."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = var.ionos_password
            secret_version = nonsensitive(sha256(var.ionos_password))
          }
        }
      }
    }

    outputs = {
      cluster_id = {
        display_name    = "Cluster ID"
        type            = "STRING"
        assignment_type = "NONE"
      }

      host = {
        display_name    = "Host"
        type            = "STRING"
        assignment_type = "NONE"
      }

      ip_address = {
        display_name    = "IP Address"
        type            = "STRING"
        assignment_type = "NONE"
      }

      port = {
        display_name    = "Port"
        type            = "INTEGER"
        assignment_type = "NONE"
      }

      lan_id = {
        display_name    = "LAN ID"
        type            = "STRING"
        assignment_type = "NONE"
      }

      postgres_version = {
        display_name    = "PostgreSQL Version"
        type            = "STRING"
        assignment_type = "NONE"
      }

      database = {
        display_name    = "Database"
        type            = "STRING"
        assignment_type = "NONE"
      }

      admin_username = {
        display_name    = "User"
        type            = "STRING"
        assignment_type = "NONE"
      }

      admin_password = {
        display_name    = "Password"
        type            = "STRING"
        assignment_type = "NONE"
        sensitive       = {}
      }

      summary = {
        display_name    = "Summary"
        type            = "STRING"
        assignment_type = "SUMMARY"
      }
    }
  }
}

terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
  }
}
