# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "ionos_datacenter" {
  assert {
    condition     = output.datacenter_building_block.status.succeeded
    error_message = "Datacenter building block run did not succeed: health status ${output.datacenter_building_block.status.health_status}, action ${output.datacenter_building_block.status.action}"
  }

  assert {
    condition     = try(jsondecode(output.datacenter_building_block.status.outputs["datacenter_name"].value), "") == output.expected_datacenter_name
    error_message = "Expected the datacenter to be named ${output.expected_datacenter_name}, got ${try(output.datacenter_building_block.status.outputs["datacenter_name"].value, "no such output")}."
  }

  # The datacenter id is a PLATFORM_TENANT_ID output, so meshStack writing it back onto the tenant
  # is what proves the round trip from the building block to the tenant worked.
  assert {
    condition     = try(jsondecode(output.datacenter_building_block.status.outputs["datacenter_id"].value), "") == output.platform_tenant_id
    error_message = "Expected the tenant's platform tenant id to be the datacenter id ${try(output.datacenter_building_block.status.outputs["datacenter_id"].value, "no such output")}, got ${output.platform_tenant_id}."
  }

  assert {
    condition     = can(regex("^[0-9a-f-]{36}$", output.platform_tenant_id))
    error_message = "Expected a UUID as the datacenter id, got ${output.platform_tenant_id}."
  }

  assert {
    condition     = startswith(try(jsondecode(output.datacenter_building_block.status.outputs["dcd_url"].value), ""), "https://dcd.ionos.com")
    error_message = "Expected dcd_url to point at the Data Center Designer, got ${try(output.datacenter_building_block.status.outputs["dcd_url"].value, "no such output")}."
  }
}
