variable "test_context" {
  type = object({
    # Receives the ordered building block.
    workspace = string

    # Owns the definition, when that is not `workspace`. Only a released version can be ordered
    # from another workspace: a draft is visible to its owner alone.
    definition_workspace = optional(string)

    # Must match the `hub.bbd_draft` the definition was deployed with: a draft has no released
    # version to order against.
    bbd_draft = bool
  })
  nullable = false
}

# Hub mode's; the definition is deployed already.
# tflint-ignore: terraform_unused_declarations
variable "backplane_secrets" {
  type      = any
  sensitive = true
}

data "meshstack_building_block_definitions" "published" {
  owned_by_workspace = coalesce(var.test_context.definition_workspace, var.test_context.workspace)
}

locals {
  # Must match `spec.display_name` in ../../meshstack_integration.tf. A deployment that renamed the
  # definition has to say so here.
  display_name = "IONOS Cloud Kubernetes Cluster"

  # `one` yields null when nothing matches, and fails outright on a duplicate display name.
  definition = one([for d in data.meshstack_building_block_definitions.published.building_block_definitions
  : d if d.spec.display_name == local.display_name])

  # `try` because the definition is null until the foundation has published it, and reading an
  # attribute of null faults before the preconditions below can say that in plain words.
  version = var.test_context.bbd_draft ? try(local.definition.version_latest, null) : try(local.definition.version_latest_release, null)
}

output "version_ref" {
  # `try` for the same reason: a missing definition or version has to reach its precondition.
  value = { uuid = try(local.version.uuid, "") }

  precondition {
    condition     = local.definition != null
    error_message = "No building block definition named '${local.display_name}' owned by workspace '${data.meshstack_building_block_definitions.published.owned_by_workspace}'. Deploy it before smoke testing it."
  }

  precondition {
    condition     = local.version != null
    error_message = "Building block definition '${local.display_name}' has no ${var.test_context.bbd_draft ? "version" : "released version"}. Check that test_context.bbd_draft matches the `hub.bbd_draft` it was deployed with."
  }
}
