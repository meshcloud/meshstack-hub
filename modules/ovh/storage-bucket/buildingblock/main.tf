data "ovh_cloud_project" "this" {
  service_name = var.project_id
}

# Bucket names are unique per region across OVHcloud, so a derived name needs a suffix. It is
# created even for a chosen name, so that switching between the two never errors on a missing one.
resource "random_string" "bucket_suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  # The project building block describes projects as `<workspace>-<project>`.
  name_prefix = replace(substr(replace(lower(data.ovh_cloud_project.this.description), "/[^a-z0-9-]/", "-"), 0, 40), "/^-+|-+$/", "")
  bucket_name = coalesce(var.bucket_name, "${local.name_prefix}-${random_string.bucket_suffix.result}")

  # Bucket regions are upper case in the API, lower case in the S3 endpoint.
  s3_endpoint = "https://s3.${lower(var.region)}.io.cloud.ovh.net"
}

# The application's S3 identity. It owns the bucket, so it keeps full control of it whatever its
# policy says; the policy keeps it away from every other bucket in the project.
resource "ovh_cloud_project_user" "this" {
  service_name = var.project_id
  description  = "S3 access to bucket ${local.bucket_name}"
  role_names   = ["objectstore_operator"]
}

resource "ovh_cloud_project_user_s3_credential" "this" {
  service_name = var.project_id
  user_id      = ovh_cloud_project_user.this.id
}

resource "ovh_cloud_project_user_s3_policy" "this" {
  service_name = var.project_id
  user_id      = ovh_cloud_project_user.this.id

  policy = jsonencode({
    Statement = [
      {
        Sid    = "Bucket"
        Effect = "Allow"
        Action = [
          "s3:GetBucketLocation",
          "s3:ListBucket",
          "s3:ListBucketVersions",
          "s3:ListBucketMultipartUploads",
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:DeleteObjectVersion",
          "s3:ListMultipartUploadParts",
          "s3:AbortMultipartUpload",
        ]
        Resource = [
          "arn:aws:s3:::${local.bucket_name}",
          "arn:aws:s3:::${local.bucket_name}/*",
        ]
      },
      {
        # OVHcloud allows listing all bucket names by default.
        Sid      = "NoBucketList"
        Effect   = "Deny"
        Action   = ["s3:ListAllMyBuckets"]
        Resource = ["*"]
      },
    ]
  })
}

resource "ovh_cloud_storage_object_bucket" "this" {
  service_name  = var.project_id
  name          = local.bucket_name
  region        = var.region
  owner_user_id = ovh_cloud_project_user.this.id

  encryption = {
    algorithm = "AES256"
  }

  versioning = {
    status = var.enable_versioning ? "ENABLED" : "SUSPENDED"
  }
}
