# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "ionos_container_registry" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["registry_name"].value), "") == output.registry_name
    error_message = "Expected registry_name ${output.registry_name}, got ${try(meshstack_building_block.this.status.outputs["registry_name"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["registry_host"].value), "") == "${output.registry_name}.cr.de-fra.ionos.com"
    error_message = "Expected registry_host ${output.registry_name}.cr.de-fra.ionos.com, got ${try(meshstack_building_block.this.status.outputs["registry_host"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["token_username"].value), "") == "meshstack"
    error_message = "Expected token_username meshstack, got ${try(meshstack_building_block.this.status.outputs["token_username"].value, "no such output")}."
  }

  assert {
    condition     = strcontains(try(jsondecode(meshstack_building_block.this.status.outputs["docker_login"].value), ""), "docker login ${output.registry_name}.cr.de-fra.ionos.com --username meshstack")
    error_message = "Unexpected docker_login: ${try(meshstack_building_block.this.status.outputs["docker_login"].value, "no such output")}."
  }

  assert {
    condition     = output.registry_status_code == 401
    error_message = "Expected the registry to answer an anonymous request with 401, got ${output.registry_status_code}."
  }
}
