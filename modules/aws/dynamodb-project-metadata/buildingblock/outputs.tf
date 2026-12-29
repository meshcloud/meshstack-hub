output "dynamodb_item_key" {
  description = "AWS account ID, the partition key of the DynamoDB item written for this account."
  value       = var.platform_tenant_id
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table the metadata was written to."
  value       = var.aws_dynamodb_table_name
}

output "dynamodb_item_url" {
  description = "AWS Console URL to view the specific item written for this project."
  value       = local.item_url
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    Metadata of AWS account `${var.platform_tenant_id}` is in DynamoDB table `${var.aws_dynamodb_table_name}`.

    | | |
    |---|---|
    | Item | `${var.partition_key_name} = ${var.platform_tenant_id}` ([Open in AWS Console](${local.item_url})) |
    | Status | `${var.account_status}` |
    | Tags | ${length(local.tag_attributes)} |
    | Team members | ${length(var.users)} |
  EOT
}
