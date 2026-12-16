run "azure_resource_group_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "azure/resource-group hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["resource_group_name"].value), "rg-"), false)
    error_message = "expected resource_group_name to start with 'rg-', got ${try(jsondecode(meshstack_building_block.this.status.outputs["resource_group_name"].value), "no such output")}"
  }

  assert {
    condition = can(regex(
      "^/subscriptions/[^/]+/resourceGroups/rg-",
      jsondecode(meshstack_building_block.this.status.outputs["resource_group_id"].value)
    ))
    error_message = "expected resource_group_id to be a valid Azure Resource Group resource ID starting with /subscriptions/.../resourceGroups/rg-, got ${try(jsondecode(meshstack_building_block.this.status.outputs["resource_group_id"].value), "no such output")}"
  }
}
