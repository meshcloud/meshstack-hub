run "azure_storage_account_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "azure/storage-account hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition = can(regex(
      "^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.Storage/storageAccounts/",
      jsondecode(meshstack_building_block.this.status.outputs["storage_account_id"].value)
    ))
    error_message = "expected storage_account_id to be a valid Azure Storage Account resource ID, got ${try(jsondecode(meshstack_building_block.this.status.outputs["storage_account_id"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["storage_account_name"].value), "st"), false)
    error_message = "expected storage_account_name to start with 'st', got ${try(jsondecode(meshstack_building_block.this.status.outputs["storage_account_name"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["storage_account_resource_group"].value), "rg-st"), false)
    error_message = "expected storage_account_resource_group to start with 'rg-st', got ${try(jsondecode(meshstack_building_block.this.status.outputs["storage_account_resource_group"].value), "no such output")}"
  }

  # Optional input: blob_soft_delete_retention_days is left out of the building block's inputs (see
  # e2e/main.tf), so soft delete is disabled and the output reports the 0 placeholder.
  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["blob_soft_delete_retention_days"].value) == 0, false)
    error_message = "expected blob_soft_delete_retention_days to be 0 (disabled), got ${try(jsondecode(meshstack_building_block.this.status.outputs["blob_soft_delete_retention_days"].value), "no such output")}"
  }

  # Gated input: restrict_network_access is true, so network_rules is asked for and its JSON
  # Schema-driven value (ip_rules) applies against a default_action of "Deny", implied by the flag.
  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["network_default_action"].value) == "Deny", false)
    error_message = "expected network_default_action to be 'Deny', got ${try(jsondecode(meshstack_building_block.this.status.outputs["network_default_action"].value), "no such output")}"
  }

  # Tag-backed input: the shared test workspace carries a BusinessUnit tag set to "M25", so
  # business_unit resolves to that value and a matching tag is applied to the storage account.
  # tags is a CODE-type output, hence the double decode (same as author/static_code in meshstack/noop).
  assert {
    condition     = try(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["tags"].value)) == { BusinessUnit = "M25" }, false)
    error_message = "expected tags to contain the resolved BusinessUnit tag, got ${try(jsondecode(meshstack_building_block.this.status.outputs["tags"].value), "no such output")}"
  }
}
