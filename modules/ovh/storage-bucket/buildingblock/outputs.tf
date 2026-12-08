output "bucket_name" {
  value       = ovh_cloud_storage_object_bucket.this.name
  description = "Name of the bucket."
}

output "s3_endpoint" {
  value       = local.s3_endpoint
  description = "S3 endpoint to reach the bucket at."
}

output "s3_user" {
  value       = ovh_cloud_project_user.this.username
  description = "Public Cloud user that may only use this bucket. Its S3 credentials are in the Control Panel."
}

output "users_url" {
  value       = local.users_url
  description = "Link to the project's Object Storage users in the OVHcloud Control Panel, where the S3 credentials are."
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    The bucket `${ovh_cloud_storage_object_bucket.this.name}` is ready at `${local.s3_endpoint}`.
    It is encrypted${var.enable_versioning ? " and keeps previous object versions" : ""}.

    It belongs to the Public Cloud user `${ovh_cloud_project_user.this.username}`, which may use only
    this bucket. Its S3 credentials are in the [Control Panel](${local.users_url}): enable S3 for
    the user if it isn't yet, then view the secret key. Give them to your application, together with the endpoint above. With the AWS CLI, for example:

    ```
    aws s3 ls s3://${ovh_cloud_storage_object_bucket.this.name} --endpoint-url ${local.s3_endpoint}
    ```
  EOT
}
