run "building_block_aws_s3_bucket_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "aws s3_bucket hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value) == "${var.test_context.run_id}-bucket", false)
    error_message = "aws s3_bucket hub building block expected bucket_name to be '${var.test_context.run_id}-bucket', got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_name"].value), "no such output")}"
  }

  # The ARN is what proves the bucket was created by the federated backplane role rather than the
  # bucket name simply being echoed back.
  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_arn"].value) == "arn:aws:s3:::${var.test_context.run_id}-bucket", false)
    error_message = "aws s3_bucket hub building block expected bucket_arn to be 'arn:aws:s3:::${var.test_context.run_id}-bucket', got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_arn"].value), "no such output")}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["bucket_uri"].value) == "s3://${var.test_context.run_id}-bucket", false)
    error_message = "aws s3_bucket hub building block expected bucket_uri to be the s3:// URI, got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_uri"].value), "no such output")}"
  }

  assert {
    condition     = try(strcontains(jsondecode(meshstack_building_block.this.status.outputs["bucket_regional_domain_name"].value), var.test_context.fixtures.aws.region), false)
    error_message = "aws s3_bucket hub building block expected bucket_regional_domain_name to name the fixture region, got ${try(jsondecode(meshstack_building_block.this.status.outputs["bucket_regional_domain_name"].value), "no such output")}"
  }
}
