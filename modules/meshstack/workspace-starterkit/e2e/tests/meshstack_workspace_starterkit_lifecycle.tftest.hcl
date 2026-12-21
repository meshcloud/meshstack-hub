# One building block whose inputs change from run to run: the project comes and goes in place, the
# TTL is raised, and the workspace has to stay the same one throughout. The last run lets the TTL run
# out, with a project the block does not manage still in the workspace, so only destroy_contents lets
# the run delete it.
#
# Several `run` blocks share one state on purpose: each changes an input, which the provider sends
# as an update and waits for the run it triggers. Neither the display name nor the version changes.

variables {
  case_suffix = "l"
}

run "without_project" {
  variables {
    with_project = false
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["project_identifier"].value), "no such output") == ""
    error_message = "A block without a project reports project identifier ${try(meshstack_building_block.this.status.outputs["project_identifier"].value, "no such output")}."
  }

  assert {
    condition     = length(output.project_identifiers) == 0
    error_message = "The workspace has projects, though none was ordered: ${jsonencode(output.project_identifiers)}."
  }

  assert {
    condition     = try(output.workspace.platform_builder_access_enabled, false)
    error_message = "The order asked for platform builder access, and the workspace does not have it."
  }

  assert {
    condition     = alltrue([for key, values in output.expected_workspace_tags : try(jsonencode(output.workspace.tags[key]), null) == jsonencode(values)])
    error_message = "The workspace tags ${try(jsonencode(output.workspace.tags), "(no workspace)")} miss the ordered ${jsonencode(output.expected_workspace_tags)}."
  }
}

run "with_project" {
  variables {
    first_workspace_created_on = run.without_project.first_workspace_created_on
    with_project               = true
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = output.project_identifiers == [output.expected_project_identifier]
    error_message = "Expected only the ordered project in the workspace, found ${jsonencode(output.project_identifiers)}."
  }

  assert {
    condition     = output.workspace_kept
    error_message = "Adding the project replaced the workspace."
  }
}

run "project_removed" {
  variables {
    first_workspace_created_on = run.with_project.first_workspace_created_on
    with_project               = false
    leftover_project           = true
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  # meshStack deletes the project only after its tenants, so it is still listed right after the run.
  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["project_identifier"].value), "no such output") == ""
    error_message = "Clearing the project left it in the building block: project identifier ${try(meshstack_building_block.this.status.outputs["project_identifier"].value, "no such output")}."
  }

  assert {
    condition     = output.workspace_kept
    error_message = "Removing the project replaced the workspace."
  }
}

# Raising the TTL extends the trial: the end date moves, and the workspace stays the same one.
run "ttl_extended" {
  variables {
    first_workspace_created_on = run.project_removed.first_workspace_created_on
    with_project               = false
    leftover_project           = true
    workspace_ttl_days         = 37
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = contains(output.expected_expiry_dates, try(jsondecode(meshstack_building_block.this.status.outputs["workspace_expiry_date"].value), null))
    error_message = "Expected the expiry date to move to one of ${jsonencode(output.expected_expiry_dates)}, got ${try(meshstack_building_block.this.status.outputs["workspace_expiry_date"].value, "no such output")}."
  }

  assert {
    condition     = anytrue([for values in try(values(output.workspace.tags), []) : length(setintersection(values, output.expected_expiry_dates)) > 0])
    error_message = "No workspace tag carries the new expiry date: ${try(jsonencode(output.workspace.tags), "(no workspace)")}."
  }

  assert {
    condition     = output.workspace_kept
    error_message = "Raising the TTL replaced the workspace."
  }
}

# A TTL of 0 days ends with the block's creation, so this run tears everything down. In hub mode a
# project the block does not manage is still there; the run succeeds only if destroy_contents deleted it.
run "expired" {
  variables {
    with_project       = false
    leftover_project   = true
    workspace_ttl_days = 0
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "The run that destroys the expired workspace did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = contains(output.expected_expiry_dates, try(jsondecode(meshstack_building_block.this.status.outputs["workspace_expiry_date"].value), null))
    error_message = "Expected expiry date today, got ${try(meshstack_building_block.this.status.outputs["workspace_expiry_date"].value, "no such output")}."
  }
}
