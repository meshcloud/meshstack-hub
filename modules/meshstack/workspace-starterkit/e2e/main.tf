variable "test_context" {
  type     = any
  nullable = false

  validation {
    condition     = can(var.test_context.workspace) && can(var.test_context.run_id)
    error_message = "test_context must provide workspace and run_id."
  }

  validation {
    condition     = can(var.test_context.owner_username)
    error_message = "test_context must provide owner_username."
  }

  validation {
    condition     = can(var.test_context.meshstack.project_identifier_suffix)
    error_message = "test_context must provide meshstack.project_identifier_suffix."
  }

  validation {
    # `try` because `test_context` is untyped, so a hub run need not set `mode` at all.
    condition     = contains(["hub", "foundation"], try(var.test_context.mode, "hub"))
    error_message = "test_context.mode must be \"hub\" (the default) or \"foundation\"."
  }
}

variable "with_project" {
  type        = bool
  default     = true
  description = "Order the building block with a project. Clearing it on a live building block destroys the project in place."
}

variable "workspace_ttl_days" {
  type        = number
  default     = 7
  description = "TTL of the order. 0 makes the next run treat the workspace as expired."
}

variable "leftover_project" {
  type        = bool
  default     = false
  description = "Create a project in the new workspace next to the building block, for destroy_contents to delete at expiry. Hub mode only: it needs the tag schema, and a foundation may deploy the definition without destroy_contents."
}

variable "case_suffix" {
  type        = string
  default     = ""
  description = "Appended to the workspace identifier. A test file that orders its own workspace needs one: meshStack keeps the name of a deleted payment method, so the next file cannot reuse the workspace identifier."
}

variable "first_workspace_created_on" {
  type        = string
  default     = null
  description = "Creation time of the workspace in the first run of a test file. `tofu test` resolves `run.<name>` only in `variables` and only for the run right before, so each run hands it on through the `first_workspace_created_on` output."
}

variable "ttl_optional" {
  type        = bool
  default     = false
  description = "Order the building block without a TTL, against a definition whose TTL input is optional. Exercises expiry tracking switched off."
}

locals {
  # `try` because `test_context` is untyped, so a hub run need not set `mode` at all.
  mode = try(var.test_context.mode, "hub")

  # A foundation published its definition with whatever TTL default it chose, so only a definition
  # built here can have an optional input to leave blank.
  omit_ttl = local.mode == "hub" && var.ttl_optional

  workspace_identifier = "${var.test_context.run_id}${var.case_suffix}"

  # The instance decides what a project may be called; nothing can derive a name from its regex.
  project_identifier = "${local.workspace_identifier}${var.test_context.meshstack.project_identifier_suffix}"

  # The instance's tag schema decides which keys a workspace may carry, and only the mandatory ones are
  # known here. `try` because foundation mode passes no tag schema; the order then sets no tags.
  workspace_tags = try(var.test_context.meshstack.tag_schema.mandatory.workspace, {})
}

module "definition" {
  source = "./modes/${local.mode}"

  test_context = var.test_context
  ttl_optional = var.ttl_optional
}

resource "meshstack_building_block" "this" {
  depends_on = [module.definition]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = module.definition.version_ref

    display_name = "${var.test_context.run_id}-workspace-starterkit"
    target_ref = {
      kind = "meshWorkspace"
      name = var.test_context.workspace
    }

    inputs = merge(
      {
        workspace_identifier     = { value = jsonencode(local.workspace_identifier) }
        workspace_display_name   = { value = jsonencode("${var.test_context.run_id} Workspace") }
        workspace_owner_username = { value = jsonencode(var.test_context.owner_username) }
        payment_method_amount    = { value = jsonencode(100) }
        workspace_options = { value = jsonencode(jsonencode(merge(
          { platform_builder_access = true, tags = local.workspace_tags },
          local.mode == "hub" ? { destroy_contents = true } : {},
        ))) }
      },
      # Leaving out an optional input is how an order clears it.
      var.with_project ? {
        project = { value = jsonencode(jsonencode({
          identifier   = local.project_identifier
          display_name = "${var.test_context.run_id} Project"
        })) }
      } : {},
      # Leaving an is_optional input out is the case under test: meshStack then sends no value.
      local.omit_ttl ? {} : {
        workspace_ttl_days = { value = jsonencode(var.workspace_ttl_days) }
      }
    )
  }
}

output "expected_workspace_identifier" {
  description = "Identifier the building block should report for the workspace it created."
  value       = local.workspace_identifier
}

output "expected_project_identifier" {
  description = "Identifier the building block should report for the project it created."
  value       = local.project_identifier
}

output "expected_payment_method_identifier" {
  description = "Identifier the building block derives for the payment method, from the workspace identifier."
  value       = "${local.workspace_identifier}-payment-method"
}

output "expected_expiry_dates" {
  description = "The expiry dates the building block may report for the TTL this case ordered."

  # Two, because the block stamps its own creation time minutes after this plan: a run straddling
  # midnight lands a day later.
  value = [
    for offset in [0, 24] :
    formatdate("YYYY-MM-DD", timeadd(plantimestamp(), "${offset + var.workspace_ttl_days * 24}h"))
  ]
}

# The starterkit orders STACKIT Project on the tenant it creates, which gives the tenant its
# project, and that block has to be final before the tenant can be deleted. Read back to find out
# whether it is, by the time our own run reports SUCCEEDED.
data "meshstack_building_blocks" "tenant" {
  depends_on         = [meshstack_building_block.this]
  project_identifier = local.project_identifier
}

output "tenant_building_blocks" {
  description = "Run outcomes of the building blocks on the created tenant."
  value = [for bb in data.meshstack_building_blocks.tenant.building_blocks : {
    succeeded     = bb.status.succeeded
    health_status = bb.status.health_status
    action        = bb.status.action
  }]
}

# Reading the workspace fails once it is gone, so the reads below happen only while its TTL runs.
data "meshstack_workspace" "created" {
  count      = var.workspace_ttl_days > 0 ? 1 : 0
  depends_on = [meshstack_building_block.this]

  metadata = {
    name = local.workspace_identifier
  }
}

output "workspace" {
  description = "The workspace the building block created, or null once it has expired."
  value = one([for workspace in data.meshstack_workspace.created : {
    created_on                      = workspace.metadata.created_on
    tags                            = workspace.metadata.tags
    platform_builder_access_enabled = workspace.spec.platform_builder_access_enabled
  }])
}

output "workspace_kept" {
  description = "Whether the workspace is still the one first_workspace_created_on names; null without it."
  value       = var.first_workspace_created_on == null ? null : try(data.meshstack_workspace.created[0].metadata.created_on == var.first_workspace_created_on, false)
}

output "first_workspace_created_on" {
  description = "Creation time of the workspace in the first run, for the next run's first_workspace_created_on."
  value       = var.first_workspace_created_on != null ? var.first_workspace_created_on : try(data.meshstack_workspace.created[0].metadata.created_on, null)
}

output "expected_workspace_tags" {
  description = "Tags the order set through the Workspace Tags input."
  value       = local.workspace_tags
}

resource "meshstack_project" "leftover" {
  depends_on = [meshstack_building_block.this]

  lifecycle {
    enabled = local.mode == "hub" && var.leftover_project
  }

  metadata = {
    name               = "${local.workspace_identifier}x${var.test_context.meshstack.project_identifier_suffix}"
    owned_by_workspace = local.workspace_identifier
  }

  spec = {
    display_name = "${var.test_context.run_id} Leftover"
    tags         = var.test_context.meshstack.tag_schema.mandatory.project
  }
}

data "meshstack_projects" "created" {
  count      = var.workspace_ttl_days > 0 ? 1 : 0
  depends_on = [meshstack_building_block.this, meshstack_project.leftover]

  owned_by_workspace = local.workspace_identifier
}

output "project_identifiers" {
  description = "Identifiers of the projects in the created workspace that are not marked for deletion. meshStack deletes a project after its tenants, so it stays listed for a while."
  value       = flatten([for list in data.meshstack_projects.created : [for project in list.projects : project.metadata.name if project.metadata.deleted_on == null]])
}
