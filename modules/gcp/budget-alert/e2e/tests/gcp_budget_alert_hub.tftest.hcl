run "building_block_gcp_budget_alert_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "gcp budget-alert hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["budget_id"].value), "billingAccounts/${var.test_context.fixtures.gcp.billing_account_id}/budgets/"), false)
    error_message = "gcp budget-alert hub building block expected budget_id under the fixtures billing account, got ${try(jsondecode(meshstack_building_block.this.status.outputs["budget_id"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["budget_url"].value), "https://console.cloud.google.com/billing/${var.test_context.fixtures.gcp.billing_account_id}/budgets/"), false)
    error_message = "gcp budget-alert hub building block expected budget_url to link the budget in the GCP console, got ${try(jsondecode(meshstack_building_block.this.status.outputs["budget_url"].value), "no such output")}"
  }

  # The notification channel is the part that needs monitoring.googleapis.com enabled on the
  # backplane project, so assert it really came into existence.
  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["notification_channel_id"].value), "projects/${var.test_context.fixtures.gcp.project_id}/notificationChannels/"), false)
    error_message = "gcp budget-alert hub building block expected notification_channel_id in the backplane project, got ${try(jsondecode(meshstack_building_block.this.status.outputs["notification_channel_id"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "Budget alert `${var.test_context.run_id}-budget`"), false)
    error_message = "gcp budget-alert hub building block expected summary to name the requested budget, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "*Monthly budget*: 100000 EUR"), false)
    error_message = "gcp budget-alert hub building block expected summary to report the requested budget amount, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }

  # Proves the CODE input arrived as YAML the building block could decode into a list, rather than as
  # the definition's default thresholds or as a quoted scalar.
  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "| 42% | ACTUAL |"), false)
    error_message = "gcp budget-alert hub building block expected summary to report the requested threshold, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }
}
