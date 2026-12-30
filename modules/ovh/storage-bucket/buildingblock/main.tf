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
  users_url   = "https://www.ovh.com/manager/#/public-cloud/pci/projects/${var.project_id}/storages/objects/users"
}

# The application's S3 identity. It owns the bucket, so it keeps full control of it whatever its
# policy says; the policy keeps it away from every other bucket in the project. OVHcloud creates S3
# credentials for the bucket owner by itself; the application team reads them in the Control Panel
# (Object Storage, Users), so no key passes through meshStack or the state.
resource "ovh_cloud_project_user" "this" {
  service_name = var.project_id
  description  = "S3 access to bucket ${local.bucket_name}"
  role_names   = ["objectstore_operator"]
}

# OVHcloud creates the S3 bucket asynchronously as its owner. For a user created moments before, that
# took 136 s in a test, and the v2 API answers 404 until then; for the same user 5 minutes later, 3 s.
# The provider gives up on the first 404 it polls, so the bucket waits until the user is a few
# minutes old.
resource "time_sleep" "user_ready" {
  create_duration = "180s"

  triggers = {
    user_id = ovh_cloud_project_user.this.id
  }
}

resource "ovh_cloud_project_user_s3_policy" "this" {
  # OVHcloud creates the S3 bucket asynchronously as its owner, this user, and the policy allows no
  # s3:CreateBucket, so it waits for the bucket.
  depends_on = [ovh_cloud_storage_object_bucket.this]

  service_name = var.project_id
  user_id      = ovh_cloud_project_user.this.id

  policy = jsonencode({
    Statement = [
      {
        # OVHcloud accepts only the actions its API schema lists; it has no s3:GetObjectVersion or
        # s3:DeleteObjectVersion.
        Sid    = "Bucket"
        Effect = "Allow"
        Action = [
          "s3:GetBucketLocation",
          "s3:ListBucket",
          "s3:ListBucketVersions",
          "s3:ListBucketMultipartUploads",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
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
  owner_user_id = time_sleep.user_ready.triggers.user_id

  encryption = {
    algorithm = "AES256"
  }

  versioning = {
    status = var.enable_versioning ? "ENABLED" : "SUSPENDED"
  }
}

# The provider cannot empty a bucket, and OVHcloud keeps a bucket that still holds objects in
# DELETING, so a destroy would time out after 20 minutes. prerun.sh reads this listing on DESTROY
# only, because it reads every page of the bucket.
# Nothing references it: its postcondition is the check.
# tflint-ignore: terraform_unused_declarations
data "ovh_cloud_storage_object_bucket_objects" "remaining" {
  service_name  = var.project_id
  bucket_id     = ovh_cloud_storage_object_bucket.this.id
  with_versions = true

  lifecycle {
    enabled = var.check_empty

    postcondition {
      condition     = (self.objects == null ? 0 : length(self.objects)) == 0
      error_message = "The bucket ${local.bucket_name} still holds objects or object versions (${(self.objects == null ? 0 : length(self.objects))}). Empty it, old versions included, then delete the building block again."
    }
  }
}
