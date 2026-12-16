run "building_block_stackit_service_account_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "stackit service-account hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(length(jsondecode(meshstack_building_block.this.status.outputs["service_account_email"].value)) > 0, false)
    error_message = "stackit service-account hub building block expected non-empty service_account_email"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["service_account_url"].value), "portal.stackit.cloud"), false)
    error_message = "stackit service-account hub building block expected service_account_url to point at the STACKIT portal, got ${try(jsondecode(meshstack_building_block.this.status.outputs["service_account_url"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["service_account_url"].value), "/service-accounts"), false)
    error_message = "stackit service-account hub building block expected service_account_url to link to the service accounts overview, got ${try(jsondecode(meshstack_building_block.this.status.outputs["service_account_url"].value), "no such output")}"
  }
}
