output "bucket_name" {
  value       = ionoscloud_s3_bucket.this.name
  description = "Name of the bucket."
}

output "region" {
  value       = ionoscloud_s3_bucket.this.region
  description = "Object Storage region of the bucket, the region an S3 client signs its requests for."
}

output "endpoint" {
  value       = "https://s3.${var.region}.ionoscloud.com"
  description = "S3 endpoint of the region."
}

output "bucket_url_path_style" {
  value       = "https://s3.${var.region}.ionoscloud.com/${ionoscloud_s3_bucket.this.name}"
  description = "Path-style URL of the bucket."
}

output "bucket_url_virtual_hosted_style" {
  value       = "https://${ionoscloud_s3_bucket.this.name}.s3.${var.region}.ionoscloud.com"
  description = "Virtual-hosted-style URL of the bucket."
}

output "dcd_url" {
  value       = "https://dcd.ionos.com/latest/"
  description = "Where members sign in to generate their Object Storage keys and browse the bucket."
}

locals {
  # Built outside the heredoc: template directives inside `<<-EOT` throw off its indentation
  # stripping, which indents these lines into a code block.
  summary_access_rows = length(local.members) == 0 ? "| *none* | the project has no members |" : join("\n", [
    for m in local.members : "| ${m.email} | ${
      m.ionos_user == null ? "none yet: no IONOS Cloud user" :
      m.ionos_user.administrator ? "all buckets, as contract administrator" :
      m.access == "write" ? "read and write" : "read"
    } |"
  ])
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    Bucket `${ionoscloud_s3_bucket.this.name}` is ready in `${var.region}` at `https://s3.${var.region}.ionoscloud.com`.

    | Member | Access |
    |---|---|
    ${local.summary_access_rows}

    Access follows your meshStack project roles: admins and users read and write, readers read.
    Each member uses an access key of their own: in the [Data Center Designer](https://dcd.ionos.com/latest/),
    open *Menu > Backup & Storage > Object Storage > Key management* and generate one. That needs the
    *Use Object Storage* privilege, which the project's admin and user groups have. A member without
    an IONOS Cloud user gets access with the next run after it exists.

    Deleting this building block deletes the bucket *with all its objects*.
  EOT
}
