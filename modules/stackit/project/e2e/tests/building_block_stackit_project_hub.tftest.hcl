run "building_block_stackit_project_hub" {
  assert {
    condition     = output.project_building_block.status.succeeded
    error_message = "stackit project hub building block expected SUCCEEDED, got health status ${output.project_building_block.status.health_status}, action ${output.project_building_block.status.action}"
  }

  assert {
    condition     = try(jsondecode(output.project_building_block.status.outputs["project_name"].value) == "${var.test_context.run_id}-prj${var.test_context.meshstack.project_identifier_suffix}", false)
    error_message = "stackit project hub building block expected the STACKIT project to be named after the meshStack project identifier '${var.test_context.run_id}-prj${var.test_context.meshstack.project_identifier_suffix}', got ${try(jsondecode(output.project_building_block.status.outputs["project_name"].value), "no such output")}"
  }

  # The project id is a PLATFORM_TENANT_ID output, so meshStack writing it back onto the tenant is
  # what proves the round trip from the building block to the tenant worked.
  assert {
    condition     = try(jsondecode(output.project_building_block.status.outputs["project_id"].value) == output.platform_tenant_id, false)
    error_message = "stackit project hub building block expected the tenant's platform tenant id to be the created STACKIT project id ${try(jsondecode(output.project_building_block.status.outputs["project_id"].value), "no such output")}, got ${output.platform_tenant_id}"
  }

  # STACKIT derives the container id from the project name plus a random discriminator, and
  # re-segments it with dashes of its own — hence the comparison on the dash-free name.
  assert {
    condition     = try(strcontains(replace(jsondecode(output.project_building_block.status.outputs["container_id"].value), "-", ""), var.test_context.run_id), false)
    error_message = "stackit project hub building block expected container_id to be derived from the project name, got ${try(jsondecode(output.project_building_block.status.outputs["container_id"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(output.project_building_block.status.outputs["project_url"].value), jsondecode(output.project_building_block.status.outputs["project_id"].value)), false)
    error_message = "stackit project hub building block expected project_url to contain the project id, got ${try(jsondecode(output.project_building_block.status.outputs["project_url"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(output.project_building_block.status.outputs["project_url"].value), "portal.stackit.cloud"), false)
    error_message = "stackit project hub building block expected project_url to point at the STACKIT portal, got ${try(jsondecode(output.project_building_block.status.outputs["project_url"].value), "no such output")}"
  }

  # The pre-run script writes the organization membership section the summary embeds, so finding it
  # here is what proves the pre-run script ran at all (over an empty user list, see main.tf).
  assert {
    condition     = try(strcontains(jsondecode(output.project_building_block.status.outputs["summary"].value), "STACKIT Organization Membership"), false)
    error_message = "stackit project hub building block expected the summary to embed the pre-run script's organization membership section, got ${try(jsondecode(output.project_building_block.status.outputs["summary"].value), "no such output")}"
  }
}
