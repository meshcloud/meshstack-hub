data "ionoscloud_contracts" "this" {}

locals {
  # The IONOS Cloud users of the project's members, keyed by lowercase email, which prerun.py looked
  # up. A member without one is missing here. Null without the file, which the bucket's
  # precondition reports.
  ionos_users_file = "${path.root}/ionos_users.json"
  ionos_users      = fileexists(local.ionos_users_file) ? jsondecode(file(local.ionos_users_file)) : null

  contract_number = format("%d", one(data.ionoscloud_contracts.this.contracts).contract_number)

  members = [
    for u in var.users : {
      email      = u.email
      access     = contains(u.roles, "admin") || contains(u.roles, "user") ? "write" : "read"
      ionos_user = local.ionos_users == null ? null : lookup(local.ionos_users, lower(u.email), null)
    }
  ]

  # An administrator's key acts as the contract, which has access to every bucket already, and a
  # policy can't name it. So only the members that are no administrators go into the policy.
  granted = [for m in local.members : m if m.ionos_user != null && !m.ionos_user.administrator]

  principals = {
    for access in ["write", "read"] : access => sort([
      for m in local.granted : "arn:aws:iam:::user/${local.contract_number}:${m.ionos_user.id}" if m.access == access
    ])
  }

  actions = {
    read = [
      "s3:GetObject",
      "s3:ListBucket",
      "s3:GetBucketLocation",
    ]
    write = [
      "s3:GetObject",
      "s3:ListBucket",
      "s3:GetBucketLocation",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:ListBucketMultipartUploads",
      "s3:ListMultipartUploadParts",
      "s3:AbortMultipartUpload",
    ]
  }

  statements = [
    for access, principals in local.principals : {
      Sid       = "project-${access}"
      Effect    = "Allow"
      Principal = { AWS = principals }
      Action    = local.actions[access]
      Resource  = ["arn:aws:s3:::${ionoscloud_s3_bucket.this.name}", "arn:aws:s3:::${ionoscloud_s3_bucket.this.name}/*"]
    } if length(principals) > 0
  ]
}

# Contract-owned: the bucket belongs to the contract, not to the user that created it, and nobody
# but the contract's administrators can use it unless the policy grants them access.
resource "ionoscloud_s3_bucket" "this" {
  name   = var.bucket_name
  region = var.region

  # Deleting the building block deletes the bucket with what the members stored in it. The admin
  # key is a provider setting, so it outlives the bucket and can delete the objects first.
  force_destroy = true

  lifecycle {
    precondition {
      condition     = local.ionos_users != null
      error_message = "ionos_users.json is missing. Run `./prerun.py < run.json` with IONOS_USERNAME and IONOS_PASSWORD set first; meshStack runs it before every run."
    }
  }
}

# IONOS rejects a policy without statements, so a project without members who have an IONOS Cloud
# user gets none.
resource "ionoscloud_s3_bucket_policy" "this" {
  lifecycle {
    enabled = length(local.statements) > 0
  }

  bucket = ionoscloud_s3_bucket.this.name
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = local.statements
  })
}
