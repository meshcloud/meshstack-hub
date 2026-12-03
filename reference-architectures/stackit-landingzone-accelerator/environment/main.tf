resource "meshstack_project" "this" {
  metadata = {
    name               = var.name
    owned_by_workspace = var.workspace
  }

  spec = {
    display_name = var.name
    tags         = merge(var.project_tags, var.project_owner_tag_key == "" ? {} : { (var.project_owner_tag_key) = [var.creator.displayName] })
  }
}

resource "meshstack_project_user_binding" "creator_admin" {
  lifecycle {
    enabled        = var.creator.type == "User" && var.creator.username != null
    ignore_changes = [metadata.name]
  }

  metadata = {
    name = uuid()
  }

  role_ref = {
    name = "Project Admin"
  }

  target_ref = meshstack_project.this.ref

  subject = {
    name = var.creator.username
  }
}

# The STACKIT project comes from the building block below, so the tenant gets its id only after that run.
resource "meshstack_tenant" "this" {
  wait_for_completion = false

  metadata = {
    owned_by_workspace = var.workspace
    owned_by_project   = meshstack_project.this.metadata.name
  }

  spec = {
    platform_ref     = var.platform_ref
    landing_zone_ref = var.landing_zone_ref
  }

  # The STACKIT Project run maps the project's users to STACKIT roles, so the binding comes first.
  depends_on = [meshstack_project_user_binding.creator_admin]
}

resource "meshstack_building_block" "project" {
  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }

  spec = {
    building_block_definition_version_ref = var.project_definition_version_ref
    display_name                          = "STACKIT Project"
    target_ref                            = meshstack_tenant.this.ref
    inputs                                = {}
  }
}

# The definition's deletion mode is PURGE, so meshStack drops this block and its state and keeps the
# project, the tenant and the STACKIT Project block. meshStack accepts it while this run is in progress.
resource "terraform_data" "self_purge" {
  depends_on = [meshstack_building_block.project]

  provisioner "local-exec" {
    command = <<-SH
      curl --silent --show-error --fail-with-body --request DELETE \
        --header "Authorization: Bearer $MESHSTACK_API_TOKEN" \
        --header "Accept: application/vnd.meshcloud.api.meshbuildingblock.v2.hal+json" \
        "$MESHSTACK_ENDPOINT/api/meshobjects/meshbuildingblocks/${var.building_block_uuid}"
    SH
  }
}
