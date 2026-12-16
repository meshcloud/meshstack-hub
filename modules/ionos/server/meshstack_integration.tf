variable "ionos_username" {
  type        = string
  description = "Username of the IONOS Cloud user the building block signs in as. It needs edit access to the datacenters it creates VMs in, and two-factor authentication off, or the API rejects its password."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  description = "Password of `ionos_username`."
}

variable "ionos_platform_type" {
  type        = string
  default     = "IONOS"
  description = "Name of the custom meshStack platform type the IONOS Cloud platform is registered as, which the definition supports."
}

variable "ionos_image_alias" {
  type        = string
  nullable    = false
  default     = "ubuntu:24.04"
  description = "IONOS image alias the VM boots from. It must be a Linux image with cloud-init, which IONOS puts the SSH key on for `ssh_username`."
}

variable "ionos_server_type" {
  type        = string
  nullable    = false
  default     = "VCPU"
  description = "IONOS server type: `VCPU` (shared vCPUs) or `ENTERPRISE` (dedicated cores)."
}

variable "cores" {
  type        = number
  nullable    = false
  default     = 1
  description = "Default number of vCPUs of a VM, which the application team may change when ordering."
}

variable "ram_gb" {
  type        = number
  nullable    = false
  default     = 2
  description = "Default RAM of a VM in GB, which the application team may change when ordering."
}

variable "disk_size_gb" {
  type        = number
  nullable    = false
  default     = 20
  description = "Size of the VM boot volume in GB."
}

variable "ssh_username" {
  type        = string
  nullable    = false
  default     = "root"
  description = "Login user the chosen image puts the SSH key on, reported in the SSH command output. IONOS public images use `root`."
}

variable "ssh_allowed_cidr" {
  type        = string
  nullable    = false
  default     = "0.0.0.0/0"
  description = "Default CIDR allowed to reach the VM on TCP 22."
}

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
  `git_ref`: Hub release reference. Set to a tag (e.g. 'v1.2.3') or branch or commit sha of meshcloud/meshstack-hub repo.
  `bbd_draft`: If true, allows changing the building block definition for upgrading dependent building blocks.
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
    display_name        = coalesce(var.bbd_display_name, "IONOS Cloud Server")
    symbol              = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/ionos/server/buildingblock/logo.png"
    description         = coalesce(var.bbd_description, "Provisions an IONOS Cloud VM with a generated SSH key and an optional personal cloud-init.")
    support_url         = "https://docs.ionos.com/cloud/compute-services/compute-engine"
    target_type         = "TENANT_LEVEL"
    run_transparency    = true
    supported_platforms = coalesce(var.meshstack.supported_platforms, [{ kind = null, name = var.ionos_platform_type, uuid = null }])

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    The **IONOS Cloud Server** building block provisions a single VM in your project's IONOS Cloud
    datacenter that you can SSH into right after ordering. The platform fixes the image, disk and
    server type; you choose the VM name, its cores and RAM, who may reach it over SSH, and an optional
    personal cloud-init.

    ## 🎯 When to use it

    Use this building block when you:
    - need a Linux VM to try something out, run a small service or a build agent
    - want to log in right away, without creating and uploading an SSH key first

    ## 💡 Usage examples

    **Example 1: A scratch VM for a spike**
    You order a VM with 1 vCPU and 2 GB, save the generated key and log in with the *SSH Command*
    output a few minutes later.

    **Example 2: A VM set up on first boot**
    You paste a `#cloud-config` that installs Docker into *Personal cloud-init*. The VM comes up with
    Docker installed.

    ## 📦 What it provisions

    - An **IONOS Cloud VM** (`${var.ionos_server_type}` server, `${var.ionos_image_alias}`,
      ${var.disk_size_gb} GB SSD) in a **public LAN** of its own. The NIC gets a public IP and its
      firewall allows **TCP 22** from the CIDR you choose and nothing else inbound. Outbound traffic
      is not filtered.
    - A **generated ED25519 key pair**. IONOS only gets the public half; the private half comes back
      as the sensitive **SSH Private Key** output, so no key has to be seeded beforehand.

    ## 🔑 Logging in

    Save the **SSH Private Key** output to a file, `chmod 600` it, and run the **SSH Command** output
    (`ssh -i <key> ${var.ssh_username}@<public ip>`). The VM needs a minute or two after the run to
    finish booting.

    ## 🧩 Personal cloud-init

    Paste a `#cloud-config` document (or a shell script) into the **Personal cloud-init** input to
    install packages or run commands on first boot. Leave it empty to boot the image unmodified. It
    runs on first boot only and can't be changed afterwards.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Provide the image, disk and server type policy | ✅ | ❌ |
    | Operate the IONOS Cloud datacenter the VM runs in | ✅ | ❌ |
    | Choose the VM size and who may SSH in | ❌ | ✅ |
    | Author the personal cloud-init | ❌ | ✅ |
    | Patch the operating system and what runs on it | ❌ | ✅ |
    | Safeguard the generated private key | ❌ | ✅ |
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
        repository_path                = "modules/ionos/server/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = {
      name = {
        display_name                   = "VM Name"
        description                    = "Name and hostname of the VM, also used for its LAN and disk."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        default_value                  = jsonencode("vm")
        value_validation_regex         = "^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$"
        validation_regex_error_message = "Lowercase letters, digits and dashes, at most 63 characters, not starting or ending with a dash."
        display_order                  = 1
      }

      cores = {
        display_name    = "Cores"
        description     = "Number of vCPUs of the VM."
        type            = "INTEGER"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode(var.cores)
        display_order   = 2
      }

      ram_gb = {
        display_name    = "RAM (GB)"
        description     = "RAM of the VM in GB."
        type            = "INTEGER"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode(var.ram_gb)
        display_order   = 3
      }

      ssh_allowed_cidr = {
        display_name           = "SSH Allowed CIDR"
        description            = "IPv4 network allowed to reach the VM on TCP 22, e.g. 203.0.113.0/24. Narrow it to an office range; 0.0.0.0/0 exposes SSH to the internet."
        type                   = "STRING"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(var.ssh_allowed_cidr)
        updateable_by_consumer = true
        display_order          = 4
      }

      cloud_init = {
        display_name    = "Personal cloud-init"
        description     = "Optional #cloud-config or shell script applied on first boot. Empty boots the image unmodified."
        type            = "CODE"
        assignment_type = "USER_INPUT"
        # IONOS takes cloud-init only when the disk is created, so a change would need a new VM.
        is_optional   = true
        display_order = 5
      }

      image_alias = {
        display_name    = "Image Alias"
        description     = "IONOS image alias the VM boots from."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_image_alias)
        display_order   = 6
      }

      disk_size_gb = {
        display_name    = "Disk Size (GB)"
        description     = "Size of the VM boot volume in GB."
        type            = "INTEGER"
        assignment_type = "STATIC"
        argument        = jsonencode(var.disk_size_gb)
        display_order   = 7
      }

      server_type = {
        display_name    = "Server Type"
        description     = "IONOS server type: VCPU or ENTERPRISE."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_server_type)
        display_order   = 8
      }

      ssh_username = {
        display_name    = "SSH Username"
        description     = "Login user the image puts the SSH key on."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ssh_username)
        display_order   = 9
      }

      # A password rather than an API token, which expires after a year at most.
      IONOS_USERNAME = {
        display_name    = "IONOS Username"
        description     = "IONOS Cloud user the building block signs in as."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(var.ionos_username)
        display_order   = 10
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
        display_order = 11
      }

      datacenter_id = {
        display_name    = "Datacenter ID"
        description     = "IONOS datacenter the VM is created in — the platform tenant id of the tenant this building block is added to."
        type            = "STRING"
        assignment_type = "PLATFORM_TENANT_ID"
        display_order   = 12
      }
    }

    outputs = {
      public_ip = {
        display_name    = "Public IP"
        type            = "STRING"
        assignment_type = "NONE"
      }

      ssh_username = {
        display_name    = "SSH Username"
        type            = "STRING"
        assignment_type = "NONE"
      }

      ssh_command = {
        display_name    = "SSH Command"
        type            = "STRING"
        assignment_type = "NONE"
      }

      ssh_private_key = {
        display_name    = "SSH Private Key"
        type            = "STRING"
        assignment_type = "NONE"
        sensitive       = {}
      }

      server_id = {
        display_name    = "Server ID"
        type            = "STRING"
        assignment_type = "NONE"
      }

      server_url = {
        display_name    = "Open Data Center Designer"
        type            = "STRING"
        assignment_type = "RESOURCE_URL"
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
