# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "otc_network" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = can(regex("^[0-9a-f-]{36}$", try(jsondecode(meshstack_building_block.this.status.outputs["vpc_id"].value), "")))
    error_message = "Expected a UUID as vpc_id, got ${try(meshstack_building_block.this.status.outputs["vpc_id"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^[0-9a-f-]{36}$", try(jsondecode(meshstack_building_block.this.status.outputs["subnet_id"].value), "")))
    error_message = "Expected a UUID as subnet_id, got ${try(meshstack_building_block.this.status.outputs["subnet_id"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["subnet_cidr"].value), "") == "10.0.0.0/24"
    error_message = "Expected the default subnet_cidr 10.0.0.0/24, got ${try(meshstack_building_block.this.status.outputs["subnet_cidr"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^(\\d{1,3}\\.){3}\\d{1,3}$", try(jsondecode(meshstack_building_block.this.status.outputs["snat_ip"].value), "")))
    error_message = "Expected an IPv4 snat_ip, got ${try(meshstack_building_block.this.status.outputs["snat_ip"].value, "no such output")}."
  }
}
