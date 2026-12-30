# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "oci_landingzone" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Landing zone building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["platform_identifier"].value), "") == "${var.test_context.run_id}-ocilz"
    error_message = "Expected platform ${var.test_context.run_id}-ocilz, got ${try(meshstack_building_block.this.status.outputs["platform_identifier"].value, "no such output")}."
  }

  assert {
    condition     = startswith(try(jsondecode(meshstack_building_block.this.status.outputs["console_url"].value), ""), "https://cloud.oracle.com/identity/compartments/${var.test_context.fixtures.oci.root_compartment_id}")
    error_message = "Expected console_url to open the root compartment, got ${try(meshstack_building_block.this.status.outputs["console_url"].value, "no such output")}."
  }

  # The summary names both landing zones, which the architecture's compartment integration created.
  assert {
    condition = alltrue([
      for lz in ["cloud-native", "sandbox"] :
      strcontains(try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), ""), "`${var.test_context.run_id}-ocilz-${lz}`")
    ])
    error_message = "Expected the summary to name landing zones ${var.test_context.run_id}-ocilz-cloud-native and -sandbox, got ${try(meshstack_building_block.this.status.outputs["summary"].value, "no such output")}."
  }
}
