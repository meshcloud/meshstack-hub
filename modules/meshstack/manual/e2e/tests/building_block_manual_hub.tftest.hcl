run "building_block_manual_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "manual hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["text"].value) == "Hello, Manual World!", false)
    error_message = "manual hub building block expected output text to be 'Hello, Manual World!', got ${try(jsondecode(meshstack_building_block.this.status.outputs["text"].value), "no such output")}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["flag"].value) == true, false)
    error_message = "manual hub building block expected output flag to be true, got ${try(jsondecode(meshstack_building_block.this.status.outputs["flag"].value), "no such output")}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["num"].value) == 42, false)
    error_message = "manual hub building block expected output num to be 42, got ${try(jsondecode(meshstack_building_block.this.status.outputs["num"].value), "no such output")}"
  }

  # SINGLE_SELECT inputs are mirrored to a STRING output by the manual runner.
  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["single_select"].value) == "option1", false)
    error_message = "manual hub building block expected output single_select to be 'option1', got ${try(jsondecode(meshstack_building_block.this.status.outputs["single_select"].value), "no such output")}"
  }
}
