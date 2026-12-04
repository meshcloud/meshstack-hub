variable "test_context" {
  type = object({
    # Receives the ordered building blocks.
    workspace = string

    # Owns the definitions, when that is not `workspace`. Only a released version can be ordered
    # from another workspace: a draft is visible to its owner alone.
    definition_workspace = optional(string)

    # Must match the `hub.bbd_draft` the definitions were deployed with: a draft has no released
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
  # The defaults of `spec.display_name` in ../../meshstack_integration.tf and in the network's. A
  # deployment that renamed a definition has to say so here.
  display_names = {
    this    = "T Cloud Public Relational Database"
    network = "T Cloud Public Network"
  }

  definitions = {
    for key, display_name in local.display_names : key => one([
      for definition in data.meshstack_building_block_definitions.published.building_block_definitions
      : definition if definition.spec.display_name == display_name
    ])
  }

  # `try` because a definition is null until the foundation has published it, and reading an
  # attribute of null faults before the preconditions below can say that in plain words.
  versions = {
    for key, definition in local.definitions : key => (
      var.test_context.bbd_draft ? try(definition.version_latest, null) : try(definition.version_latest_release, null)
    )
  }

  missing_definitions = [for key, definition in local.definitions : local.display_names[key] if definition == null]
  missing_versions    = [for key, version in local.versions : local.display_names[key] if version == null]
}

output "version_ref" {
  # `try` for the same reason: a missing definition or version has to reach its precondition.
  value = { uuid = try(local.versions.this.uuid, "") }

  precondition {
    condition     = length(local.missing_definitions) == 0
    error_message = "No building block definition named ${join(", ", formatlist("'%s'", local.missing_definitions))} owned by workspace '${data.meshstack_building_block_definitions.published.owned_by_workspace}'. Deploy it before smoke testing it."
  }

  precondition {
    condition     = length(local.missing_versions) == 0
    error_message = "Building block definition ${join(", ", formatlist("'%s'", local.missing_versions))} has no ${var.test_context.bbd_draft ? "version" : "released version"}. Check that test_context.bbd_draft matches the `hub.bbd_draft` it was deployed with."
  }
}

output "network_version_ref" {
  value = { uuid = try(local.versions.network.uuid, "") }
}
