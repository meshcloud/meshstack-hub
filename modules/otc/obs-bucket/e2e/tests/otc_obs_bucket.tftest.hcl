# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "otc_obs_bucket" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value), "") == "${var.test_context.run_id}-obs"
    error_message = "Expected bucket_name ${var.test_context.run_id}-obs, got ${try(meshstack_building_block.this.status.outputs["bucket_name"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^https://obs\\.[a-z0-9-]+\\.otc\\.t-systems\\.com$", try(jsondecode(meshstack_building_block.this.status.outputs["obs_endpoint"].value), "")))
    error_message = "Expected a regional OBS endpoint, got ${try(meshstack_building_block.this.status.outputs["obs_endpoint"].value, "no such output")}."
  }

  assert {
    # An IAM access key ID is 20 uppercase letters and digits.
    condition     = can(regex("^[A-Z0-9]{20}$", try(jsondecode(meshstack_building_block.this.status.outputs["access_key"].value), "")))
    error_message = "Expected an access key ID in access_key."
  }
}
