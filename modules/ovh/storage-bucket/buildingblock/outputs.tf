output "bucket_name" {
  value       = ovh_cloud_storage_object_bucket.this.name
  description = "Name of the bucket."
}

output "s3_endpoint" {
  value       = local.s3_endpoint
  description = "S3 endpoint to reach the bucket at."
}

output "access_key" {
  value       = ovh_cloud_project_user_s3_credential.this.access_key_id
  sensitive   = true
  description = "Access key of the user that may only use this bucket."
}

output "secret_key" {
  value       = ovh_cloud_project_user_s3_credential.this.secret_access_key
  sensitive   = true
  description = "Secret key belonging to `access_key`."
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    The bucket `${ovh_cloud_storage_object_bucket.this.name}` is ready at `${local.s3_endpoint}`.
    It is encrypted${var.enable_versioning ? " and keeps previous object versions" : ""}.

    The outputs *Access Key* and *Secret Key* belong to a user that may use only this bucket. Give
    them to your application as its S3 credentials, together with the endpoint above. With the AWS
    CLI, for example:

    ```
    aws s3 ls s3://${ovh_cloud_storage_object_bucket.this.name} --endpoint-url ${local.s3_endpoint}
    ```
  EOT
}
