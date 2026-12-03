# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "otc_cce" {
  assert {
    condition     = meshstack_building_block.network.status.succeeded
    error_message = "Network building block run did not succeed: health status ${meshstack_building_block.network.status.health_status}, action ${meshstack_building_block.network.status.action}"
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["cluster_name"].value), "") == "${var.test_context.run_id}-cce"
    error_message = "Expected cluster_name ${var.test_context.run_id}-cce, got ${try(meshstack_building_block.this.status.outputs["cluster_name"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^[0-9a-f-]{36}$", try(jsondecode(meshstack_building_block.this.status.outputs["cluster_id"].value), "")))
    error_message = "Expected a UUID as cluster_id, got ${try(meshstack_building_block.this.status.outputs["cluster_id"].value, "no such output")}."
  }

  assert {
    condition     = startswith(try(jsondecode(meshstack_building_block.this.status.outputs["api_endpoint"].value), ""), "https://")
    error_message = "Expected an https URL as api_endpoint, got ${try(meshstack_building_block.this.status.outputs["api_endpoint"].value, "no such output")}."
  }

  assert {
    condition     = strcontains(try(jsondecode(meshstack_building_block.this.status.outputs["kubeconfig"].value), ""), "clusters:")
    error_message = "Expected a kubeconfig in kubeconfig."
  }
}
