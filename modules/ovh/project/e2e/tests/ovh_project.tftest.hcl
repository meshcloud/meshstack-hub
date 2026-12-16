run "ovh_project" {
  assert {
    condition     = output.project_building_block.status.succeeded
    error_message = "ovh project building block expected SUCCEEDED, got health status ${output.project_building_block.status.health_status}, action ${output.project_building_block.status.action}"
  }

  # The project id is a PLATFORM_TENANT_ID output, so meshStack writing it back onto the tenant is
  # what proves the round trip worked.
  assert {
    condition     = try(jsondecode(output.project_building_block.status.outputs["project_id"].value) == output.platform_tenant_id, false)
    error_message = "ovh project building block expected the tenant's platform tenant id to be the created project id ${try(jsondecode(output.project_building_block.status.outputs["project_id"].value), "no such output")}, got ${coalesce(output.platform_tenant_id, "null")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(output.project_building_block.status.outputs["project_url"].value), jsondecode(output.project_building_block.status.outputs["project_id"].value)), false)
    error_message = "ovh project building block expected project_url to contain the project id, got ${try(jsondecode(output.project_building_block.status.outputs["project_url"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(output.project_building_block.status.outputs["project_urn"].value), "urn:v1:"), false)
    error_message = "ovh project building block expected an IAM resource URN, got ${try(jsondecode(output.project_building_block.status.outputs["project_urn"].value), "no such output")}"
  }

  # The summary names the project by its description, which proves the workspace and project
  # identifiers reached the building block.
  assert {
    condition     = try(strcontains(jsondecode(output.project_building_block.status.outputs["summary"].value), output.expected_project_description), false)
    error_message = "ovh project building block expected the summary to name the project '${output.expected_project_description}', got ${try(jsondecode(output.project_building_block.status.outputs["summary"].value), "no such output")}"
  }
}
