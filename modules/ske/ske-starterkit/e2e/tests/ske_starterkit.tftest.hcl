# Mode-agnostic: asserts on the building block only, so it runs unchanged whether the definition was
# built from hub source or already deployed by a foundation.
run "ske_starterkit" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "ske-starterkit building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = can(regex("^https://", jsondecode(meshstack_building_block.this.status.outputs["app_link_dev"].value)))
    error_message = "ske-starterkit building block expected app_link_dev to be a URL, got ${try(jsondecode(meshstack_building_block.this.status.outputs["app_link_dev"].value), "no such output")}"
  }

  assert {
    condition     = can(regex("^https://", jsondecode(meshstack_building_block.this.status.outputs["app_link_prod"].value)))
    error_message = "ske-starterkit building block expected app_link_prod to be a URL, got ${try(jsondecode(meshstack_building_block.this.status.outputs["app_link_prod"].value), "no such output")}"
  }

  assert {
    condition     = can(regex("is set up and deployed in workspace", jsondecode(meshstack_building_block.this.status.outputs["summary"].value)))
    error_message = "ske-starterkit building block expected a summary output that says the application is set up"
  }

  # The app must actually serve traffic over a valid (cert-manager-issued) TLS certificate.
  assert {
    condition     = data.external.app_probe["dev"].result.status == "200"
    error_message = "dev app endpoint expected HTTP 200 over verified TLS, got ${data.external.app_probe["dev"].result.status}"
  }

  assert {
    condition     = data.external.app_probe["prod"].result.status == "200"
    error_message = "prod app endpoint expected HTTP 200 over verified TLS, got ${data.external.app_probe["prod"].result.status}"
  }
}
