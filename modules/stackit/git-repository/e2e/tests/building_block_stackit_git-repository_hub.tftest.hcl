run "building_block_stackit_git_repository_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "stackit git-repository hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "is ready on STACKIT Git Forgejo"), false)
    error_message = "stackit git-repository hub building block expected summary to contain 'is ready on STACKIT Git Forgejo', got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }

  assert {
    condition     = can(regex("^${var.test_context.forgejo_base_url}/${var.test_context.forgejo_organization}/${var.test_context.run_id}-repo\\.git$", jsondecode(meshstack_building_block.this.status.outputs["repository_clone_url"].value)))
    error_message = "stackit git-repository hub building block expected repository_clone_url to match pattern, got ${try(jsondecode(meshstack_building_block.this.status.outputs["repository_clone_url"].value), "no such output")}"
  }
}
