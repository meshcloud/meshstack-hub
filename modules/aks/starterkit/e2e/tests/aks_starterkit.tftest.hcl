# The building block succeeds only if both GitHub Actions connectors dispatched their deploy workflow
# and that run succeeded.
run "aks_starterkit" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "aks-starterkit building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = can(regex("^https://github.com/[^/]+/${var.test_context.run_id}-[0-9a-f]{8}$", jsondecode(meshstack_building_block.this.status.outputs["github_repo_url"].value)))
    error_message = "aks-starterkit building block expected github_repo_url to name a repository of this run, got ${try(jsondecode(meshstack_building_block.this.status.outputs["github_repo_url"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["dev_link"].value), "https://${var.test_context.run_id}-dev."), false)
    error_message = "aks-starterkit building block expected dev_link to start with https://${var.test_context.run_id}-dev., got ${try(jsondecode(meshstack_building_block.this.status.outputs["dev_link"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["prod_link"].value), "https://${var.test_context.run_id}."), false)
    error_message = "aks-starterkit building block expected prod_link to start with https://${var.test_context.run_id}., got ${try(jsondecode(meshstack_building_block.this.status.outputs["prod_link"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "This starter kit has set up the following resources"), false)
    error_message = "aks-starterkit building block expected a summary output that lists the resources it set up"
  }
}
