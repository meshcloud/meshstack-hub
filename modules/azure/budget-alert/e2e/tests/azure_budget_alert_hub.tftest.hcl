run "azure_budget_alert_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "azure/budget-alert hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["budget_amount"].value) == 1000, false)
    error_message = "expected budget_amount to be 1000, got ${try(jsondecode(meshstack_building_block.this.status.outputs["budget_amount"].value), "no such output")}"
  }

  # main.tf orders the block with both addresses in one comma-separated string. The summary lists
  # local.contact_emails_list one address per line, so finding both as their own bullets is what
  # proves split(",") + trimspace produced two clean recipients rather than one malformed address.
  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "- e2e-test@example.com\n"), false)
    error_message = "expected summary to list e2e-test@example.com as its own alert recipient, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "- e2e-test-second@example.com"), false)
    error_message = "expected summary to list e2e-test-second@example.com as its own alert recipient, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }
}
