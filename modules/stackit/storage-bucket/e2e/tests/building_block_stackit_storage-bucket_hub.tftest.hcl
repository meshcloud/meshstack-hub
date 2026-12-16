run "building_block_stackit_storage_bucket_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "stackit storage-bucket hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value) == "${var.test_context.run_id}-bucket", false)
    error_message = "stackit storage-bucket hub building block expected bucket_name to be '${var.test_context.run_id}-bucket', got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["bucket_url_path_style"].value), "${var.test_context.run_id}-bucket"), false)
    error_message = "stackit storage-bucket hub building block expected bucket_url_path_style to contain bucket name, got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_url_path_style"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["bucket_url_path_style"].value), "object.storage.eu01.onstackit.cloud"), false)
    error_message = "stackit storage-bucket hub building block expected bucket_url_path_style to contain STACKIT domain, got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_url_path_style"].value), "no such output")}"
  }

  assert {
    condition     = try(length(jsondecode(meshstack_building_block.this.status.outputs["s3_access_key"].value)) > 0, false)
    error_message = "stackit storage-bucket hub building block expected non-empty s3_access_key"
  }
}
