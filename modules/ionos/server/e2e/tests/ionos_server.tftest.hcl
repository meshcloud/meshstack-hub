# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "ionos_server" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = can(regex("^(\\d{1,3}\\.){3}\\d{1,3}$", try(jsondecode(meshstack_building_block.this.status.outputs["public_ip"].value), "")))
    error_message = "Expected an IPv4 public_ip, got ${try(meshstack_building_block.this.status.outputs["public_ip"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^[0-9a-f-]{36}$", try(jsondecode(meshstack_building_block.this.status.outputs["server_id"].value), "")))
    error_message = "Expected a UUID as server_id, got ${try(meshstack_building_block.this.status.outputs["server_id"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["ssh_username"].value), "") == "root"
    error_message = "Expected ssh_username 'root', got ${try(meshstack_building_block.this.status.outputs["ssh_username"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["ssh_command"].value), "") == "ssh root@${try(jsondecode(meshstack_building_block.this.status.outputs["public_ip"].value), "")}"
    error_message = "ssh_command does not match 'ssh root@<public_ip>': ${try(meshstack_building_block.this.status.outputs["ssh_command"].value, "no such output")}."
  }

  assert {
    condition     = startswith(try(jsondecode(meshstack_building_block.this.status.outputs["ssh_private_key"].value), ""), "-----BEGIN OPENSSH PRIVATE KEY-----")
    error_message = "Expected a generated OpenSSH private key in ssh_private_key."
  }

  assert {
    condition     = startswith(try(jsondecode(meshstack_building_block.this.status.outputs["server_url"].value), ""), "https://dcd.ionos.com")
    error_message = "Expected server_url to point at the Data Center Designer, got ${try(meshstack_building_block.this.status.outputs["server_url"].value, "no such output")}."
  }
}
