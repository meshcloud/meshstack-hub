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
  description = "Username of the IONOS Cloud user the building block signs in as, with the privilege to create Kubernetes clusters and edit access to the tenants' datacenters, for example a contract administrator. Two-factor authentication must be off for it, or the API rejects its password."
}

variable "ionos_password" {
  type        = string
  sensitive   = true
  description = "Password of `ionos_username`."
}

variable "ionos_k8s_version" {
  type        = string
  default     = "1.35.10"
  description = "Kubernetes version new clusters are created with. Must be one IONOS Cloud offers, see `GET https://api.ionos.com/cloudapi/v6/k8s/versions`."
}

variable "ionos_platform_type" {
  type        = string
  default     = "IONOS"
  description = "Name of the custom meshStack platform type the IONOS Cloud platform is registered as; the definition supports it unless `meshstack.supported_platforms` says otherwise."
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
    display_name        = coalesce(var.bbd_display_name, "IONOS Cloud Kubernetes Cluster")
    symbol              = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/modules/ionos/kubernetes/buildingblock/logo.png"
    description         = coalesce(var.bbd_description, "Provisions an IONOS Cloud Managed Kubernetes cluster with a node pool in your datacenter and hands you an admin kubeconfig.")
    support_url         = "https://docs.ionos.com/cloud/containers/managed-kubernetes"
    target_type         = "TENANT_LEVEL"
    run_transparency    = true
    supported_platforms = coalesce(var.meshstack.supported_platforms, [{ kind = null, name = var.ionos_platform_type, uuid = null }])

    readme = coalesce(var.bbd_readme, chomp(<<-EOT
    This building block creates an IONOS Cloud Managed Kubernetes cluster with one node pool, whose
    worker nodes run in your project's virtual datacenter, and gives you a cluster-admin kubeconfig as
    an output.

    ## 🎯 When to use it

    Use this building block when you:
    - want to run containerized workloads on a managed Kubernetes control plane
    - need the worker nodes in the same datacenter as your servers and other resources

    IONOS Cloud runs the control plane. Creating a cluster with one node took about 5 minutes in our
    tests, and can take up to 40 when IONOS Cloud is busy; deleting it takes about as long. IONOS Cloud upgrades the Kubernetes patch level in the weekly maintenance window.

    ## 💡 Usage examples

    **Example 1: A first cluster for a team**
    A team orders a cluster with one small node, copies the kubeconfig output and deploys its services
    with kubectl or Helm.

    **Example 2: More capacity**
    A team that outgrows its node raises the number of nodes on the building block, and IONOS Cloud
    adds worker nodes to the pool. The vCPUs and RAM per node are fixed once the cluster exists.

    ## 📦 Resources created

    - **Managed Kubernetes cluster** with a public Kubernetes API.
    - **One node pool** `<name>-pool` in your datacenter, with the chosen number of nodes, vCPUs and
      RAM, and an SSD per node.

    ## 📊 Shared Responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Provide the datacenter and credentials for the cluster | ✅ | ❌ |
    | Create the cluster and its node pool | ✅ | ❌ |
    | Operate the control plane and apply patch upgrades | ✅ | ❌ |
    | Keep the kubeconfig secret | ❌ | ✅ |
    | Deploy, secure and monitor workloads on the cluster | ❌ | ✅ |
    | Size the node pool for the workloads | ❌ | ✅ |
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
        repository_path                = "modules/ionos/kubernetes/buildingblock"
        ref_name                       = var.hub.git_ref
        async                          = false
        enforce_lock_file              = true
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = {
      name = {
        display_name                   = "Cluster Name"
        description                    = "Name of the cluster: 3-40 lowercase letters, digits and dashes, starting with a letter."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        value_validation_regex         = "^[a-z][a-z0-9-]{1,38}[a-z0-9]$"
        validation_regex_error_message = "Use 3-40 lowercase letters, digits and dashes; start with a letter and do not end with a dash."
        display_order                  = 10
      }

      # IONOS Cloud scales a node pool in place, but refuses to change the size of its nodes, so
      # only the count stays editable.
      node_count = {
        display_name           = "Nodes"
        description            = "Number of worker nodes, 1 to 10."
        type                   = "INTEGER"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(1)
        updateable_by_consumer = true
        display_order          = 20
      }

      node_cores = {
        display_name    = "vCPUs per Node"
        description     = "vCPU cores of each worker node, 1 to 8. Fixed once the node pool exists."
        type            = "INTEGER"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode(1)
        display_order   = 30
      }

      node_ram_gb = {
        display_name    = "RAM per Node (GiB)"
        description     = "RAM of each worker node in GiB, 2 to 32. Fixed once the node pool exists."
        type            = "INTEGER"
        assignment_type = "USER_INPUT"
        default_value   = jsonencode(2)
        display_order   = 40
      }

      datacenter_id = {
        display_name    = "Datacenter ID"
        description     = "Virtual datacenter the worker nodes run in."
        type            = "STRING"
        assignment_type = "PLATFORM_TENANT_ID"
      }

      k8s_version = {
        display_name    = "Kubernetes Version"
        description     = "Kubernetes version new clusters are created with."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.ionos_k8s_version)
      }

      # A password rather than an API token, which expires after a year at most.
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

      cluster_name = {
        display_name    = "Cluster Name"
        type            = "STRING"
        assignment_type = "NONE"
      }

      k8s_version = {
        display_name    = "Kubernetes Version"
        type            = "STRING"
        assignment_type = "NONE"
      }

      api_endpoint = {
        display_name    = "Kubernetes API"
        type            = "STRING"
        assignment_type = "NONE"
      }

      # Carries a cluster-admin token; the members of the project own the cluster and need it.
      kubeconfig = {
        display_name    = "Kubeconfig"
        type            = "STRING"
        assignment_type = "NONE"
      }

      dcd_url = {
        display_name    = "Open Data Center Designer"
        type            = "STRING"
        assignment_type = "SIGN_IN_URL"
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
