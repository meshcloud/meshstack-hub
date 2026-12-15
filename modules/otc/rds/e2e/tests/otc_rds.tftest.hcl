# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "otc_rds" {
  assert {
    condition     = meshstack_building_block.network.status.succeeded
    error_message = "Network building block run did not succeed: health status ${meshstack_building_block.network.status.health_status}, action ${meshstack_building_block.network.status.action}"
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    # The network's default subnet, which the database must sit in.
    condition     = startswith(try(jsondecode(meshstack_building_block.this.status.outputs["host"].value), ""), "10.0.0.")
    error_message = "Expected a host in the network's subnet 10.0.0.0/24, got ${try(meshstack_building_block.this.status.outputs["host"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["port"].value), 0) == 5432
    error_message = "Expected the PostgreSQL port 5432, got ${try(meshstack_building_block.this.status.outputs["port"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["db_version"].value), "") != ""
    error_message = "Expected the engine version the database runs in db_version."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["admin_username"].value), "") != ""
    error_message = "Expected the administrative user in admin_username."
  }
}
