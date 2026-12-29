data "aws_caller_identity" "current" {}

resource "aws_dynamodb_table" "this" {
  name         = var.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = var.partition_key_name

  attribute {
    name = var.partition_key_name
    type = "S"
  }
}

data "aws_iam_openid_connect_provider" "runner" {
  for_each = toset(var.runner_identities[*].issuer)

  url = each.key
}

locals {
  trusted_identities = concat(
    var.workload_identity_federation == null ? [] : [{
      oidc_provider_arn = var.oidc_provider_arn
      issuer            = var.workload_identity_federation.issuer
      audience          = var.workload_identity_federation.audience
      subjects          = var.workload_identity_federation.subjects
    }],
    [
      for identity in var.runner_identities : {
        oidc_provider_arn = data.aws_iam_openid_connect_provider.runner[identity.issuer].arn
        issuer            = identity.issuer
        audience          = identity.audience
        subjects          = [identity.subject]
      }
      if identity.subject != null
    ],
  )
}

data "aws_iam_policy_document" "assume_role" {
  lifecycle {
    precondition {
      condition     = length(local.trusted_identities) > 0
      error_message = "runner_identities has no entry with a subject, so no run could assume the role. Pass at least one entry with a subject, or set workload_identity_federation together with oidc_provider_arn."
    }

    precondition {
      condition     = var.workload_identity_federation == null || var.oidc_provider_arn != null
      error_message = "Set oidc_provider_arn together with workload_identity_federation."
    }
  }

  dynamic "statement" {
    for_each = local.trusted_identities

    content {
      effect = "Allow"
      principals {
        type        = "Federated"
        identifiers = [statement.value.oidc_provider_arn]
      }
      actions = ["sts:AssumeRoleWithWebIdentity"]

      condition {
        test     = "StringEquals"
        variable = "${trimprefix(statement.value.issuer, "https://")}:aud"
        values   = [statement.value.audience]
      }

      condition {
        test     = "StringLike"
        variable = "${trimprefix(statement.value.issuer, "https://")}:sub"
        values   = statement.value.subjects
      }
    }
  }
}

locals {
  role_name   = "${var.name}-role"
  policy_name = "${var.name}-policy"
}

resource "aws_iam_role" "this" {
  name               = local.role_name
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

data "aws_iam_policy_document" "dynamodb_write" {
  statement {
    effect = "Allow"
    # Full item-level write access on the table. The building block normally retires accounts
    # (mesh_accountStatus = "retired") rather than deleting them, but DeleteItem is granted so the
    # table can also be cleaned up / items removed when needed.
    actions = [
      "dynamodb:PutItem",
      "dynamodb:UpdateItem",
      "dynamodb:DeleteItem",
      "dynamodb:GetItem",
    ]
    resources = [aws_dynamodb_table.this.arn]
  }
}

resource "aws_iam_policy" "dynamodb_write" {
  name        = local.policy_name
  description = "Lets the DynamoDB Project Metadata building block write the items of its table."
  policy      = data.aws_iam_policy_document.dynamodb_write.json
}

resource "aws_iam_role_policy_attachment" "dynamodb_write" {
  role       = aws_iam_role.this.name
  policy_arn = aws_iam_policy.dynamodb_write.arn
}
