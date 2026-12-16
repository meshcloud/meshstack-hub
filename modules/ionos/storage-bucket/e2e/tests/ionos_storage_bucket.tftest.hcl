# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "ionos_storage_bucket" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "Building block run did not succeed: health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value), "") == "${var.test_context.run_id}-bucket"
    error_message = "Expected bucket_name ${var.test_context.run_id}-bucket, got ${try(meshstack_building_block.this.status.outputs["bucket_name"].value, "no such output")}."
  }

  assert {
    condition     = can(regex("^https://s3\\.(eu-central-[34]|us-central-1)\\.ionoscloud\\.com$", try(jsondecode(meshstack_building_block.this.status.outputs["endpoint"].value), "")))
    error_message = "Expected the S3 endpoint of a contract-owned region, got ${try(meshstack_building_block.this.status.outputs["endpoint"].value, "no such output")}."
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_url_virtual_hosted_style"].value), "") == "https://${var.test_context.run_id}-bucket.s3.${try(jsondecode(meshstack_building_block.this.status.outputs["region"].value), "")}.ionoscloud.com"
    error_message = "Expected the virtual-hosted URL of the bucket, got ${try(meshstack_building_block.this.status.outputs["bucket_url_virtual_hosted_style"].value, "no such output")}."
  }
}
