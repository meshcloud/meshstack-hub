variable "test_context" {
  type = object({
    hub_git_ref = string
    workspace   = string
    run_id      = string

    meshstack = object({
      project_identifier_suffix = string
      tag_schema = object({
        mandatory = object({
          project        = map(list(string))
          payment_method = map(list(string))
        })
      })
    })

    fixtures = object({
      github = object({
        owner      = string
        repository = string
        branch     = optional(string, "main")
      })
      gitlab = object({
        project_id = string
        branch     = optional(string, "main")
      })
      azuredevops = object({
        organization  = string
        project       = string
        repository_id = string
        pipeline_id   = string
        branch        = optional(string, "refs/heads/main")
      })
      stackit = object({
        secrets_manager_instance_id = string
        secrets_path_prefix         = string
        ske_platform = object({
          kube_host = string
        })
      })
    })
  })
  nullable = false
}

variable "secrets_manager_username" {
  type     = string
  nullable = false
}

variable "secrets_manager_password" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "github_app_id" {
  type     = string
  nullable = false
}

variable "github_app_private_key" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "github_app_installation_id" {
  type     = string
  nullable = false
}

variable "gitlab_pipeline_trigger_token" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "azuredevops_personal_access_token" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "run_controller_image" {
  type        = string
  default     = "ghcr.io/meshcloud/run-controller:tf-cache-server"
  description = "Run-controller image. A controller built from runner `main` carries a version no image tag has, so the Job image needs a tag too."
}

variable "run_controller_job_image" {
  type    = string
  default = "ghcr.io/meshcloud/building-block-runner:tf-cache-server"
}

variable "run_controller_cache_image" {
  type    = string
  default = "ghcr.io/meshcloud/building-block-runner-cache:tf-cache-server"
}

locals {
  secrets_manager_address     = "https://prod.sm.eu01.stackit.cloud"
  secrets_manager_instance_id = var.test_context.fixtures.stackit.secrets_manager_instance_id

  ske_kubeconfig = yamldecode(ephemeral.vault_kv_secret_v2.ske_kubeconfig.data.kubeconfig)
  kube_host      = var.test_context.fixtures.stackit.ske_platform.kube_host

  project_identifier = "${var.test_context.run_id}-rc${var.test_context.meshstack.project_identifier_suffix}"

  runner_ref = jsondecode(jsondecode(meshstack_building_block.run_controller.status.outputs["runner_ref"].value))

  github_repository_name = one(slice(split("/", var.test_context.fixtures.github.repository), 1, 2))

  # tflint-ignore: terraform_unused_declarations
  controller_metrics = jsondecode(data.external.controller_metrics.result.samples)
  # tflint-ignore: terraform_unused_declarations
  cache_metrics = jsondecode(data.external.cache_metrics.result.samples)
}

ephemeral "vault_kv_secret_v2" "ske_kubeconfig" {
  mount = local.secrets_manager_instance_id
  name  = "${var.test_context.fixtures.stackit.secrets_path_prefix}ske/cluster"
}

module "kubernetes_platform" {
  source = "../../../ske/ske-starterkit/e2e/modes/hub/meshstack_kubernetes_platform"

  kube_host = local.kube_host
  workspace = var.test_context.workspace
  run_id    = var.test_context.run_id
}

resource "meshstack_project" "this" {
  metadata = {
    name               = local.project_identifier
    owned_by_workspace = var.test_context.workspace
  }

  spec = {
    display_name = "${var.test_context.run_id} Run Controller"
    tags         = var.test_context.meshstack.tag_schema.mandatory.project
  }
}

resource "meshstack_tenant" "this" {
  depends_on          = [module.kubernetes_platform]
  wait_for_completion = true

  metadata = {
    owned_by_workspace = var.test_context.workspace
    owned_by_project   = meshstack_project.this.metadata.name
  }

  spec = {
    platform_ref     = module.kubernetes_platform.platform_ref
    landing_zone_ref = module.kubernetes_platform.landing_zone_refs["dev"]
  }
}

module "run_controller" {
  source = "../"

  bbd_display_name = "${var.test_context.run_id} Building Block Run Controller"

  kubernetes_api_server_url  = local.kube_host
  kubernetes_backplane_name  = "${var.test_context.run_id}-run-controller"
  run_controller_image       = var.run_controller_image
  run_controller_job_image   = var.run_controller_job_image
  run_controller_cache_image = var.run_controller_cache_image
  # dev limits API keys to 90 days.
  runner_api_key_validity_days = 90

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

resource "meshstack_building_block" "run_controller" {
  depends_on          = [module.run_controller]
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.run_controller.building_block_definition.version_ref

    display_name = "${var.test_context.run_id}-run-controller"
    target_ref   = meshstack_tenant.this.ref
    inputs       = {}
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

resource "meshstack_tag_definition" "noop" {
  spec = {
    target_kind  = "meshWorkspace"
    key          = "${var.test_context.run_id}-run-controller-noop-tag"
    display_name = "${var.test_context.run_id} Run Controller NoOp Tag"
    value_type   = { string = {} }
  }
}

resource "meshstack_workspace_tag" "noop" {
  workspace = var.test_context.workspace
  key       = meshstack_tag_definition.noop.spec.key
  values    = ["e2e-tag-value"]
}

resource "meshstack_payment_method" "noop" {
  metadata = {
    name               = "${var.test_context.run_id}-rc-noop-pm"
    owned_by_workspace = var.test_context.workspace
  }
  spec = {
    display_name = "${var.test_context.run_id} Run Controller NoOp Payment Method"
    tags         = var.test_context.meshstack.tag_schema.mandatory.payment_method
  }
}

module "noop" {
  source = "../../noop"

  bbd_display_name = "${var.test_context.run_id} Run Controller NoOp"
  tag_object       = "WORKSPACE"
  tag_key          = meshstack_tag_definition.noop.spec.key

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    runner_ref                  = local.runner_ref
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

resource "meshstack_building_block" "noop" {
  depends_on          = [module.noop, meshstack_workspace_tag.noop]
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.noop.building_block_definition.version_ref

    display_name = "${var.test_context.run_id}-run-controller-noop"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = {
      flag              = { value = jsonencode(true) }
      num               = { value = jsonencode(1) }
      text              = { value = jsonencode("Hello, World!") }
      conditional_text  = { value = jsonencode("Shown because flag is true") }
      deploy_settings   = { value = jsonencode(jsonencode({ greeting = "Hello from e2e", shout = true })) }
      sensitive_text    = { sensitive = { secret_value = "Hidden value" } }
      single_select     = { value = jsonencode("single1") }
      multi_select      = { value = jsonencode(["multi1", "multi2"]) }
      multi_select_json = { value = jsonencode(["multi2", "multi1"]) }
      payment_method    = { value = jsonencode(meshstack_payment_method.noop.ref) }
      operator_text     = { value = jsonencode("Set by the platform operator") }
    }
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

data "external" "controller_metrics" {
  depends_on = [meshstack_building_block.noop]

  program = ["python3", "${path.module}/read_pod_metrics.py"]
  query = {
    secrets_manager_username = var.secrets_manager_username
    secrets_manager_password = var.secrets_manager_password
    secrets_manager_mount    = local.secrets_manager_instance_id
    kubeconfig_path          = "${var.test_context.fixtures.stackit.secrets_path_prefix}ske/cluster"
    namespace                = meshstack_tenant.this.spec.platform_tenant_id
    pod_label_selector       = "app=run-controller"
    port                     = 2112
    metric_prefix            = "building_block_runner_tf_"
    wait_for                 = "building_block_runner_tf_runs_total"
  }
}

data "external" "cache_metrics" {
  depends_on = [meshstack_building_block.noop]

  program = ["python3", "${path.module}/read_pod_metrics.py"]
  query = {
    secrets_manager_username = var.secrets_manager_username
    secrets_manager_password = var.secrets_manager_password
    secrets_manager_mount    = local.secrets_manager_instance_id
    kubeconfig_path          = "${var.test_context.fixtures.stackit.secrets_path_prefix}ske/cluster"
    namespace                = meshstack_tenant.this.spec.platform_tenant_id
    pod_label_selector       = "app=run-controller-cache"
    port                     = 8080
    metric_prefix            = "building_block_runner_cache_"
    wait_for                 = "building_block_runner_cache_requests_total"
  }
}

resource "github_branch" "ephemeral" {
  repository    = local.github_repository_name
  branch        = "${var.test_context.run_id}/run-controller-github-workflow"
  source_branch = var.test_context.fixtures.github.branch
}

module "github_workflow" {
  source = "../../github-workflow"

  bbd_display_name         = "${var.test_context.run_id} Run Controller GitHub Workflow"
  integration_display_name = "${var.test_context.run_id} Run Controller GitHub Integration"

  github_owner               = var.test_context.fixtures.github.owner
  github_app_id              = var.github_app_id
  github_app_installation_id = var.github_app_installation_id
  github_app_private_key     = var.github_app_private_key
  github_repository          = var.test_context.fixtures.github.repository
  github_branch              = github_branch.ephemeral.branch
  github_async               = false
  github_destroy_workflow    = "destroy.yml"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    runner_ref                  = local.runner_ref
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

resource "meshstack_building_block" "github_workflow" {
  # The delete run dispatches the destroy workflow, which lives on the ephemeral branch.
  depends_on          = [module.github_workflow, github_branch.ephemeral]
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.github_workflow.building_block_definition.version_ref

    display_name = "${var.test_context.run_id}-run-controller-github-workflow"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = {
      environment = { value = jsonencode("dev") }
    }
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

module "gitlab_pipeline" {
  source = "../../gitlab-pipeline"

  bbd_display_name         = "${var.test_context.run_id} Run Controller GitLab Pipeline"
  integration_display_name = "${var.test_context.run_id} Run Controller GitLab Integration"

  gitlab_pipeline_trigger_token = var.gitlab_pipeline_trigger_token
  gitlab_project_id             = var.test_context.fixtures.gitlab.project_id
  gitlab_branch                 = var.test_context.fixtures.gitlab.branch

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    runner_ref                  = local.runner_ref
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

resource "meshstack_building_block" "gitlab_pipeline" {
  depends_on          = [module.gitlab_pipeline]
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.gitlab_pipeline.building_block_definition.version_ref

    display_name = "${var.test_context.run_id}-run-controller-gitlab-pipeline"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = {
      text           = { value = jsonencode("Hello, World!") }
      num            = { value = jsonencode(1) }
      flag           = { value = jsonencode(true) }
      single_select  = { value = jsonencode("single1") }
      multi_select   = { value = jsonencode(["multi1", "multi2"]) }
      json_form      = { value = jsonencode(jsonencode({ region = "eu-central-1", replicas = 2 })) }
      sensitive_text = { sensitive = { secret_value = "Hidden value" } }
      operator_text  = { value = jsonencode("Set by the platform operator") }
    }
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

resource "azuredevops_git_repository_branch" "ephemeral" {
  repository_id = var.test_context.fixtures.azuredevops.repository_id
  name          = "${var.test_context.run_id}/run-controller-azure-devops-pipeline"
  ref_branch    = var.test_context.fixtures.azuredevops.branch
}

module "azure_devops_pipeline" {
  source = "../../azure-devops-pipeline"

  bbd_display_name         = "${var.test_context.run_id} Run Controller Azure DevOps Pipeline"
  integration_display_name = "${var.test_context.run_id} Run Controller Azure DevOps Integration"

  azuredevops_organization          = var.test_context.fixtures.azuredevops.organization
  azuredevops_project               = var.test_context.fixtures.azuredevops.project
  azuredevops_personal_access_token = var.azuredevops_personal_access_token
  azuredevops_repository_id         = var.test_context.fixtures.azuredevops.repository_id
  azuredevops_pipeline_id           = var.test_context.fixtures.azuredevops.pipeline_id
  azuredevops_ref_name              = "refs/heads/${azuredevops_git_repository_branch.ephemeral.name}"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    runner_ref                  = local.runner_ref
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

resource "meshstack_building_block" "azure_devops_pipeline" {
  # The delete run queues the pipeline, whose file lives on the ephemeral branch.
  depends_on          = [module.azure_devops_pipeline, azuredevops_git_repository_branch.ephemeral]
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.azure_devops_pipeline.building_block_definition.version_ref

    display_name = "${var.test_context.run_id}-run-controller-azure-devops-pipeline"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = {
      environment = { value = jsonencode("dev") }
    }
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

module "manual" {
  source = "../../manual"

  bbd_display_name = "${var.test_context.run_id} Run Controller Manual"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    runner_ref                  = local.runner_ref
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }
}

resource "meshstack_building_block" "manual" {
  depends_on          = [module.manual]
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.manual.building_block_definition.version_ref

    display_name = "${var.test_context.run_id}-run-controller-manual"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = {
      text          = { value = jsonencode("Hello, Manual World!") }
      flag          = { value = jsonencode(true) }
      num           = { value = jsonencode(42) }
      single_select = { value = jsonencode("option1") }
    }
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}
