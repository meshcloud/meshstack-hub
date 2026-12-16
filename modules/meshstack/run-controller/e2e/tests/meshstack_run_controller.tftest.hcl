run "secrets_reader" {
  module {
    source = "./secrets-reader"
  }
}

run "meshstack_run_controller" {
  variables {
    secrets_manager_username = run.secrets_reader.username
    secrets_manager_password = run.secrets_reader.password
  }

  assert {
    condition     = meshstack_building_block.run_controller.status.succeeded
    error_message = "run-controller building block expected SUCCEEDED, got health status ${meshstack_building_block.run_controller.status.health_status}, action ${meshstack_building_block.run_controller.status.action}"
  }

  assert {
    condition     = local.runner_ref.kind == "meshBuildingBlockRunner" && local.runner_ref.uuid != ""
    error_message = "run-controller building block expected output runner_ref to reference a meshBuildingBlockRunner, got ${try(jsondecode(meshstack_building_block.run_controller.status.outputs["runner_ref"].value), "no such output")}"
  }

  assert {
    condition     = meshstack_building_block.noop.status.succeeded
    error_message = "noop building block expected SUCCEEDED, got health status ${meshstack_building_block.noop.status.health_status}, action ${meshstack_building_block.noop.status.action}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.noop.status.outputs["text"].value), "Hello, World! aws-cli/2"), false)
    error_message = "noop building block expected output text to start with 'Hello, World! aws-cli/2', got ${try(jsondecode(meshstack_building_block.noop.status.outputs["text"].value), "no such output")}"
  }

  assert {
    condition     = data.external.controller_metrics.result.error == ""
    error_message = "run-controller metrics could not be read: ${data.external.controller_metrics.result.error}"
  }

  assert {
    condition     = anytrue([for s in local.controller_metrics : s.name == "building_block_runner_tf_provider_runs_total" && try(s.labels.provider, "") == "hashicorp/external" && can(regex("^2\\.[0-9]+\\.[0-9]+$", s.labels.version)) && s.value >= 1])
    error_message = "run-controller metrics expected a building_block_runner_tf_provider_runs_total series for hashicorp/external 2.x, the provider of the noop module, got ${jsonencode([for s in local.controller_metrics : s if s.name == "building_block_runner_tf_provider_runs_total"])}"
  }

  assert {
    condition     = anytrue([for s in local.controller_metrics : s.name == "building_block_runner_tf_tool_runs_total" && s.labels == { tool = "awscli2", source = "wrapper" } && s.value >= 1])
    error_message = "run-controller metrics expected building_block_runner_tf_tool_runs_total to count the aws wrapper that the noop run calls, got ${jsonencode([for s in local.controller_metrics : s if s.name == "building_block_runner_tf_tool_runs_total"])}"
  }

  # The noop state holds only terraform_data, whose built-in provider is no main provider.
  assert {
    condition = alltrue([for metric in ["building_block_runner_tf_state_size_bytes", "building_block_runner_tf_state_resources"] : anytrue([
      for s in local.controller_metrics : s.name == "${metric}_count" && s.labels == { main_provider = "none" } && s.value >= 1
      ]) && anytrue([
      for s in local.controller_metrics : s.name == "${metric}_sum" && s.labels == { main_provider = "none" } && s.value >= 1
    ])])
    error_message = "run-controller metrics expected building_block_runner_tf_state_size_bytes and building_block_runner_tf_state_resources to observe the noop state with main_provider none, got ${jsonencode([for s in local.controller_metrics : s if startswith(s.name, "building_block_runner_tf_state_") && !endswith(s.name, "_bucket")])}"
  }

  assert {
    condition     = data.external.cache_metrics.result.error == ""
    error_message = "cache metrics could not be read: ${data.external.cache_metrics.result.error}"
  }

  assert {
    condition     = sum(concat([0], [for s in local.cache_metrics : s.value if s.name == "building_block_runner_cache_requests_total" && try(s.labels.kind, "") == "provider-zip" && try(s.labels.result, "") != "error"])) >= 1
    error_message = "cache metrics expected building_block_runner_cache_requests_total to count a provider zip of the noop run that the cache served, got ${jsonencode([for s in local.cache_metrics : s if s.name == "building_block_runner_cache_requests_total"])}"
  }

  assert {
    condition     = sum(concat([0], [for s in local.cache_metrics : s.value if s.name == "building_block_runner_cache_requests_total" && try(s.labels.kind, "") == "nix" && try(s.labels.result, "") != "error"])) >= 1
    error_message = "cache metrics expected building_block_runner_cache_requests_total to count a nix request for the aws cli of the noop run that the cache served, got ${jsonencode([for s in local.cache_metrics : s if s.name == "building_block_runner_cache_requests_total"])}"
  }

  assert {
    condition     = meshstack_building_block.github_workflow.status.succeeded
    error_message = "github workflow building block expected SUCCEEDED, got health status ${meshstack_building_block.github_workflow.status.health_status}, action ${meshstack_building_block.github_workflow.status.action}"
  }

  assert {
    condition     = meshstack_building_block.gitlab_pipeline.status.succeeded
    error_message = "gitlab pipeline building block expected SUCCEEDED, got health status ${meshstack_building_block.gitlab_pipeline.status.health_status}, action ${meshstack_building_block.gitlab_pipeline.status.action}"
  }

  assert {
    condition     = meshstack_building_block.azure_devops_pipeline.status.succeeded
    error_message = "azure devops pipeline building block expected SUCCEEDED, got health status ${meshstack_building_block.azure_devops_pipeline.status.health_status}, action ${meshstack_building_block.azure_devops_pipeline.status.action}"
  }

  assert {
    condition     = meshstack_building_block.manual.status.succeeded
    error_message = "manual building block expected SUCCEEDED, got health status ${meshstack_building_block.manual.status.health_status}, action ${meshstack_building_block.manual.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.manual.status.outputs["text"].value) == "Hello, Manual World!", false)
    error_message = "manual building block expected output text to be 'Hello, Manual World!', got ${try(jsondecode(meshstack_building_block.manual.status.outputs["text"].value), "no such output")}"
  }
}
