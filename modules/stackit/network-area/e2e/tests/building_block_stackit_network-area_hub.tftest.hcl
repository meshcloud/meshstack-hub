run "building_block_stackit_network_area_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "stackit network-area hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["network_area_name"].value) == "${var.test_context.run_id}-na", false)
    error_message = "stackit network-area hub building block expected network_area_name to be '${var.test_context.run_id}-na', got ${try(jsondecode(meshstack_building_block.this.status.outputs["network_area_name"].value), "no such output")}"
  }

  assert {
    condition     = try(length(jsondecode(meshstack_building_block.this.status.outputs["network_area_id"].value)) > 0, false)
    error_message = "stackit network-area hub building block expected non-empty network_area_id"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["transfer_network"].value) == "10.235.0.0/24", false)
    error_message = "stackit network-area hub building block expected transfer_network to be '10.235.0.0/24', got ${try(jsondecode(meshstack_building_block.this.status.outputs["transfer_network"].value), "no such output")}"
  }

  # network_ranges is a CODE output, so its value decodes twice.
  assert {
    condition     = try(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["network_ranges"].value)) == ["10.234.0.0/16"], false)
    error_message = "stackit network-area hub building block expected network_ranges to be ['10.234.0.0/16'], got ${try(meshstack_building_block.this.status.outputs["network_ranges"].value, "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["network_area_url"].value), jsondecode(meshstack_building_block.this.status.outputs["network_area_id"].value)), false)
    error_message = "stackit network-area hub building block expected network_area_url to contain the network area id, got ${try(jsondecode(meshstack_building_block.this.status.outputs["network_area_url"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["network_area_url"].value), "portal.stackit.cloud"), false)
    error_message = "stackit network-area hub building block expected network_area_url to point at the STACKIT portal, got ${try(jsondecode(meshstack_building_block.this.status.outputs["network_area_url"].value), "no such output")}"
  }
}
