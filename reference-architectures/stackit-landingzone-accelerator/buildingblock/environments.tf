locals {
  environment_display_names = {
    for key, lz in local.landing_zones : key => var.playground_mode ? "STACKIT Environment ${key} (${local.platform_identifier})" : "STACKIT Environment ${key}"
  }
}

resource "meshstack_building_block_definition" "environment" {
  for_each = local.landing_zones

  metadata = {
    owned_by_workspace = var.workspace
    tags               = local.tags.building_block
  }

  spec = {
    display_name     = local.environment_display_names[each.key]
    symbol           = "https://raw.githubusercontent.com/meshcloud/meshstack-hub/${var.hub.git_ref}/reference-architectures/stackit-landingzone-accelerator/buildingblock/logo.png"
    description      = "Creates a project with a tenant on landing zone ${each.value.display_name} of ${local.display_name}, and its STACKIT project."
    support_url      = "https://github.com/stackitcloud/stackit-landing-zone"
    target_type      = "WORKSPACE_LEVEL"
    run_transparency = true

    readme = chomp(<<-EOT
    This building block creates a complete environment in one order: a meshStack project with the
    tags your platform team set, a tenant on the landing zone **${each.value.display_name}** of
    **${local.display_name}**, and the **STACKIT Project** building block on that tenant. The STACKIT
    project lands in the landing zone's folder. You become Project Admin of the project.

    The building block removes itself once the environment exists. The project, its tenant and the
    STACKIT project stay, as if you had created them in meshPanel.

    ## 💡 Usage examples

    **Example 1: a new application**
    A team orders the environment with the name `shop-dev` and gets the project `shop-dev` with a
    STACKIT project of the same name.

    ## 📊 Shared responsibility

    | Responsibility | Platform Team | Application Team |
    |---|:---:|:---:|
    | Provide the landing zone and the project tags | ✅ | ❌ |
    | Create the project, tenant and STACKIT project | ✅ | ❌ |
    | Choose the project name | ❌ | ✅ |
    | Manage project members and the resources in the STACKIT project | ❌ | ✅ |
    EOT
    )
  }

  version_spec = {
    draft         = true
    runner_ref    = local.runner_ref
    deletion_mode = "PURGE"

    permissions = [
      "BUILDINGBLOCK_LIST",
      "BUILDINGBLOCK_SAVE",
      "BUILDINGBLOCK_DELETE",
      "PROJECT_LIST",
      "PROJECT_SAVE",
      "PROJECTPRINCIPALROLE_LIST",
      "PROJECTPRINCIPALROLE_SAVE",
      "TENANT_LIST",
      "TENANT_SAVE",
    ]

    implementation = {
      terraform = {
        terraform_version              = "1.12.5"
        repository_url                 = "https://github.com/meshcloud/meshstack-hub.git"
        repository_path                = "reference-architectures/stackit-landingzone-accelerator/environment"
        ref_name                       = var.hub.git_ref
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = {
      name = {
        display_name                   = "Project Name"
        description                    = "Identifier of the meshStack project and name of its STACKIT project."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        value_validation_regex         = "^[a-z0-9](?:[a-z0-9-]{0,28}[a-z0-9])?$"
        validation_regex_error_message = "Use 1 to 30 lowercase letters, digits and dashes, starting and ending with a letter or digit."
        display_order                  = 10
      }

      workspace = {
        display_name    = "Workspace Identifier"
        description     = "Workspace that owns the project."
        type            = "STRING"
        assignment_type = "WORKSPACE_IDENTIFIER"
      }

      creator = {
        display_name    = "Creator"
        description     = "Who ordered the environment. A user becomes Project Admin."
        type            = "CODE"
        assignment_type = "AUTHOR"
      }

      building_block_uuid = {
        display_name    = "Building Block UUID"
        description     = "This building block, which the run purges once the environment exists."
        type            = "STRING"
        assignment_type = "BUILDING_BLOCK_UUID"
      }

      platform_ref = {
        display_name    = "Platform"
        description     = "Platform of the tenant."
        type            = "CODE"
        assignment_type = "STATIC"
        argument        = jsonencode(jsonencode(module.stackit_integration.platform_ref))
      }

      landing_zone_ref = {
        display_name    = "Landing Zone"
        description     = "Landing zone of the tenant."
        type            = "CODE"
        assignment_type = "STATIC"
        argument        = jsonencode(jsonencode(module.stackit_integration.landingzone_refs[each.key]))
      }

      project_definition_version_ref = {
        display_name    = "STACKIT Project Definition Version"
        description     = "Version of the STACKIT Project definition ordered on the tenant."
        type            = "CODE"
        assignment_type = "STATIC"
        argument        = jsonencode(jsonencode({ uuid = module.stackit_integration.building_block_definition.version_ref.uuid }))
      }

      project_tags = {
        display_name    = "Project Tags"
        description     = "Tags of the project."
        type            = "CODE"
        assignment_type = "STATIC"
        argument        = jsonencode(jsonencode(each.value.project_tags))
      }

      project_owner_tag_key = {
        display_name    = "Project Owner Tag Key"
        description     = "Project tag that gets the display name of whoever orders the environment. Empty sets no such tag."
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(coalesce(var.tags.project_owner_tag_key, ""))
      }
    }
  }
}
