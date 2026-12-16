run "building_block_gcp_storage_bucket_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "gcp storage-bucket hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value) == "${var.test_context.run_id}-bucket", false)
    error_message = "gcp storage-bucket hub building block expected bucket_name to be '${var.test_context.run_id}-bucket', got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["bucket_url"].value), "console.cloud.google.com/storage/browser/${var.test_context.run_id}-bucket"), false)
    error_message = "gcp storage-bucket hub building block expected bucket_url to link the bucket in the GCP console, got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_url"].value), "no such output")}"
  }

  # GCS reports bucket locations in upper case (EUROPE-WEST1), so compare case-insensitively.
  assert {
    condition     = try(strcontains(lower(jsondecode(meshstack_building_block.this.status.outputs["summary"].value)), "*location*: europe-west1"), false)
    error_message = "gcp storage-bucket hub building block expected summary to report the requested location, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "gs://${var.test_context.run_id}-bucket"), false)
    error_message = "gcp storage-bucket hub building block expected summary to contain the gsutil URI, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }
}
