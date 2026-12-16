run "ovh_storage_bucket" {
  assert {
    condition     = output.bucket_building_block.status.succeeded
    error_message = "ovh storage bucket building block expected SUCCEEDED, got health status ${output.bucket_building_block.status.health_status}, action ${output.bucket_building_block.status.action}"
  }

  assert {
    condition     = try(jsondecode(output.bucket_building_block.status.outputs["bucket_name"].value) == output.expected_bucket_name, false)
    error_message = "ovh storage bucket building block expected bucket_name ${output.expected_bucket_name}, got ${try(jsondecode(output.bucket_building_block.status.outputs["bucket_name"].value), "no such output")}"
  }

  # The definition's region defaults to GRA.
  assert {
    condition     = try(jsondecode(output.bucket_building_block.status.outputs["s3_endpoint"].value) == "https://s3.gra.io.cloud.ovh.net", false)
    error_message = "ovh storage bucket building block expected the GRA S3 endpoint, got ${try(jsondecode(output.bucket_building_block.status.outputs["s3_endpoint"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(output.bucket_building_block.status.outputs["s3_user"].value), "user-"), false)
    error_message = "ovh storage bucket building block expected an OVHcloud Public Cloud user name, got ${try(jsondecode(output.bucket_building_block.status.outputs["s3_user"].value), "no such output")}"
  }

  # The link only leads to the credentials if it names the tenant's project, which proves the
  # platform tenant id reached the building block.
  assert {
    condition     = try(endswith(jsondecode(output.bucket_building_block.status.outputs["users_url"].value), "/projects/${output.project_id}/storages/objects/users"), false)
    error_message = "ovh storage bucket building block expected users_url to point at the Object Storage users of project ${output.project_id}, got ${try(jsondecode(output.bucket_building_block.status.outputs["users_url"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(output.bucket_building_block.status.outputs["summary"].value), output.expected_bucket_name), false)
    error_message = "ovh storage bucket building block expected the summary to name the bucket ${output.expected_bucket_name}, got ${try(jsondecode(output.bucket_building_block.status.outputs["summary"].value), "no such output")}"
  }
}
