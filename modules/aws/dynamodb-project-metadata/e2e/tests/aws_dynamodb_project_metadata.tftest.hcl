run "aws_dynamodb_project_metadata" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "aws dynamodb-project-metadata building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  # The item key is the PLATFORM_TENANT_ID meshStack resolved from the tenant, an AWS account ID.
  assert {
    condition     = try(can(regex("^[0-9]{12}$", jsondecode(meshstack_building_block.this.status.outputs["dynamodb_item_key"].value))), false)
    error_message = "expected dynamodb_item_key to be an AWS account ID, got ${try(jsondecode(meshstack_building_block.this.status.outputs["dynamodb_item_key"].value), "no such output")}"
  }

  # The summary renders only after the item was written, and carries the status the apply wrote.
  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "`active`"), false)
    error_message = "expected the summary to report status active, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }
}
