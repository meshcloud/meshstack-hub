variable "test_context" {
  type = object({
    hub_git_ref = string
    workspace   = string
    run_id      = string

    meshstack = object({
      runner_ref = object({
        kind = string
        uuid = string
      })
    })

    fixtures = object({
      aws = object({
        account_id = string
        region     = string
      })
    })
  })
  nullable = false
}

# Credentials come from the environment: the CI role in the smoke-test account, or the developer's
# own session locally. allowed_account_ids turns a wrong session into an error instead of a table in
# someone else's account.
provider "aws" {
  region              = var.test_context.fixtures.aws.region
  allowed_account_ids = [var.test_context.fixtures.aws.account_id]
}

module "dynamodb_project_metadata" {
  source = "../../../"

  meshstack = {
    owning_workspace_identifier = var.test_context.workspace
    tags                        = {}
    runner_ref                  = var.test_context.meshstack.runner_ref
  }
  hub = {
    git_ref   = var.test_context.hub_git_ref
    bbd_draft = true
  }

  bbd_display_name = "${var.test_context.run_id} AWS DynamoDB Project Metadata"

  aws_region              = var.test_context.fixtures.aws.region
  aws_dynamodb_table_name = "${var.test_context.run_id}-metadata"
  backplane_name          = "${var.test_context.run_id}-ddb"
}

output "version_ref" {
  value = module.dynamodb_project_metadata.building_block_definition.version_ref
}
