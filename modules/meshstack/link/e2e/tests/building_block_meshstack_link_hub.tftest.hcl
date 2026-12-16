run "building_block_meshstack_link_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "meshstack link hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = can(regex("^https?://", jsondecode(meshstack_building_block.this.status.outputs["url"].value)))
    error_message = "meshstack link hub building block expected url output to look like an URL, got ${try(jsondecode(meshstack_building_block.this.status.outputs["url"].value), "no such output")}"
  }

  assert {
    condition     = try(output.expected_url == null || jsondecode(meshstack_building_block.this.status.outputs["url"].value) == output.expected_url, false)
    error_message = "meshstack link hub building block expected url output '${output.expected_url}', got ${try(jsondecode(meshstack_building_block.this.status.outputs["url"].value), "no such output")}"
  }

  assert {
    condition     = try(trimspace(jsondecode(meshstack_building_block.this.status.outputs["summary"].value)) != "", false)
    error_message = "meshstack link hub building block expected a non-empty summary output"
  }

  # Verifies the markdown round-trips intact — tables, pipes and backticks included.
  assert {
    condition     = try(output.expected_summary == null || jsondecode(meshstack_building_block.this.status.outputs["summary"].value) == output.expected_summary, false)
    error_message = "meshstack link hub building block expected summary output to match the configured markdown, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }
}
