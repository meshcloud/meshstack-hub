run "building_block_stackit_network_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "stackit network hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(length(jsondecode(meshstack_building_block.this.status.outputs["network_id"].value)) > 0, false)
    error_message = "stackit network hub building block expected non-empty network_id"
  }

  # The network area allocates the CIDR, so only the prefix length is predictable.
  assert {
    condition     = try(endswith(jsondecode(meshstack_building_block.this.status.outputs["network_cidr"].value), "/28"), false)
    error_message = "stackit network hub building block expected a /28 network_cidr, got ${try(jsondecode(meshstack_building_block.this.status.outputs["network_cidr"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["network_url"].value), jsondecode(meshstack_building_block.this.status.outputs["network_id"].value)), false)
    error_message = "stackit network hub building block expected network_url to contain the network id, got ${try(jsondecode(meshstack_building_block.this.status.outputs["network_url"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["network_url"].value), "portal.stackit.cloud"), false)
    error_message = "stackit network hub building block expected network_url to point at the STACKIT portal, got ${try(jsondecode(meshstack_building_block.this.status.outputs["network_url"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "${var.test_context.run_id}-net"), false)
    error_message = "stackit network hub building block expected the summary to name the network, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }
}
