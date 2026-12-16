# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "ionos_postgresql" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = can(regex("^[0-9a-f-]{36}$", try(jsondecode(meshstack_building_block.this.status.outputs["cluster_id"].value), "")))
    error_message = "Expected a UUID as cluster_id, got ${try(meshstack_building_block.this.status.outputs["cluster_id"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^pg-[0-9a-f]+\\.postgresql\\.[a-z-]+\\.ionoscloud\\.com$", try(jsondecode(meshstack_building_block.this.status.outputs["host"].value), "")))
    error_message = "Expected an IONOS DBaaS host name, got ${try(meshstack_building_block.this.status.outputs["host"].value, "no such output")}."
  }

  # Without a LAN ID the building block creates a LAN and puts the cluster on the default address.
  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["ip_address"].value), "") == "192.168.1.2"
    error_message = "Expected the default address 192.168.1.2, got ${try(meshstack_building_block.this.status.outputs["ip_address"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^[0-9]+$", try(jsondecode(meshstack_building_block.this.status.outputs["lan_id"].value), "")))
    error_message = "Expected the numeric ID of the LAN created for the cluster, got ${try(meshstack_building_block.this.status.outputs["lan_id"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["port"].value), 0) == 5432
    error_message = "Expected the PostgreSQL port 5432, got ${try(meshstack_building_block.this.status.outputs["port"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["database"].value), "") == "app" && try(jsondecode(meshstack_building_block.this.status.outputs["admin_username"].value), "") == "app_admin"
    error_message = "Expected the default database app and user app_admin, got ${try(meshstack_building_block.this.status.outputs["database"].value, "no such output")} and ${try(meshstack_building_block.this.status.outputs["admin_username"].value, "no such output")}."
  }
}
