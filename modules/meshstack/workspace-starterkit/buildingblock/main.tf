# Pins "now" once, at plan time (lifecycle.enabled needs a known value, unlike a real creation
# timestamp). ignore_changes keeps it stable on every later run.
resource "time_static" "created" {
  rfc3339 = plantimestamp()

  lifecycle {
    ignore_changes = [rfc3339]
  }
}

locals {
  # A null TTL switches expiry tracking off: nothing gets a date, and no run tears anything down.
  expiry_timestamp = var.workspace_ttl_days == null ? null : timeadd(time_static.created.rfc3339, "${var.workspace_ttl_days * 24}h")
  expiry_date      = local.expiry_timestamp == null ? null : formatdate("YYYY-MM-DD", local.expiry_timestamp)

  expired     = local.expiry_timestamp != null && timecmp(plantimestamp(), local.expiry_timestamp) > 0
  has_project = !local.expired && var.project != null && var.platform_ref != null && var.landing_zone_ref != null

  expiry_tags = local.expiry_date == null ? {} : { (var.workspace_expiry_tag_key) = [local.expiry_date] }

  payment_method_identifier = "${var.workspace_identifier}-payment-method"
}

# Every resource below is gated on `!local.expired`, so the first run after the TTL has elapsed tears
# down everything this block created.
resource "meshstack_workspace" "this" {
  lifecycle {
    enabled = !local.expired
  }

  metadata = {
    name = var.workspace_identifier
    tags = merge(var.tags.workspace, var.workspace_options.tags, local.expiry_tags)
  }

  spec = {
    display_name                    = var.workspace_display_name
    platform_builder_access_enabled = var.workspace_options.platform_builder_access
  }
}

resource "meshstack_payment_method" "this" {
  lifecycle {
    enabled = !local.expired
  }

  metadata = {
    name               = local.payment_method_identifier
    owned_by_workspace = meshstack_workspace.this.metadata.name
  }

  spec = {
    display_name = "${var.workspace_display_name} Budget"
    amount       = var.payment_method_amount
    # Same computed date as the workspace's expiry tag, not a separate input: the payment method has no
    # reason to outlive (or expire before) the workspace it is scoped to.
    expiration_date = local.expiry_date
    tags            = var.tags.payment_method
  }
}

resource "meshstack_project" "this" {
  lifecycle {
    enabled = local.has_project
  }

  metadata = {
    name               = var.project.identifier
    owned_by_workspace = meshstack_workspace.this.metadata.name
  }

  spec = {
    display_name       = coalesce(var.project.display_name, var.project.identifier)
    payment_method_ref = meshstack_payment_method.this.ref
    tags               = var.tags.project
  }
}

resource "meshstack_tenant" "this" {
  lifecycle {
    enabled = local.has_project
  }

  # Without a building block ordered below, deleting the tenant is what deprovisions the landing
  # zone's own building block, and meshStack refuses the delete while that block is not in a final
  # state. With one, the tenant only gets its Platform Tenant ID from that block's run, which creation
  # would wait for forever; the block is deleted, and waited for, before the tenant.
  wait_for_completion = var.tenant_building_block == null
  wait_for_deletion   = true

  # Destroy runs this edge backwards, which is the point: the tenant goes before the bindings.
  # A project user binding is a tenant-determined input of the landing zone's building block, so
  # removing one marks that block as awaiting a run — and a tenant delete racing that marker is
  # rejected. Creating the binding first also spares the block one reconcile run.
  depends_on = [meshstack_project_user_binding.admin]

  metadata = {
    owned_by_workspace = meshstack_workspace.this.metadata.name
    owned_by_project   = meshstack_project.this.metadata.name
  }

  spec = {
    platform_ref     = var.platform_ref
    landing_zone_ref = var.landing_zone_ref
  }
}

resource "meshstack_building_block" "tenant" {
  lifecycle {
    enabled = local.has_project && var.tenant_building_block != null

    # The platform team upgrades all blocks of the definition, and a run must not move one back to this pin.
    ignore_changes = [spec.building_block_definition_version_ref]

    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = var.tenant_building_block.definition_version_ref
    display_name                          = var.tenant_building_block.display_name
    target_ref                            = meshstack_tenant.this.ref
    inputs                                = {}
  }
}

resource "meshstack_workspace_user_binding" "owner" {
  lifecycle {
    enabled = !local.expired
  }

  metadata = {
    name = "${var.workspace_identifier}-owner"
  }

  role_ref = {
    name = var.workspace_role_name
  }

  target_ref = {
    name = meshstack_workspace.this.metadata.name
  }

  subject = {
    name = var.workspace_owner_username
  }

  expiry_date = local.expiry_date
}

# A project user binding is named meshStack-wide, but the project identifier is only unique within its
# owning workspace (two orders can pick the same one), so "${project_identifier}-admin" collides
# across orders. Generate a stable random id instead.
resource "random_uuid" "project_admin_binding" {
  lifecycle {
    enabled = local.has_project
  }
}

resource "meshstack_project_user_binding" "admin" {
  depends_on = [meshstack_workspace_user_binding.owner]

  lifecycle {
    enabled = local.has_project
  }

  metadata = {
    name = random_uuid.project_admin_binding.result
  }

  role_ref = {
    name = var.project_role_name
  }

  target_ref = meshstack_project.this.ref

  subject = {
    name = var.workspace_owner_username
  }
}

# Destroyed before everything above, so the workspace is empty but for this block's own resources
# when OpenTofu destroys them. It exists even with destroy_contents off, so switching the option off
# never runs the script.
resource "terraform_data" "workspace_contents" {
  depends_on = [meshstack_payment_method.this, meshstack_project.this, meshstack_tenant.this, meshstack_workspace_user_binding.owner]

  lifecycle {
    enabled = !local.expired
  }

  input = {
    destroy_contents = var.workspace_options.destroy_contents
    workspace        = meshstack_workspace.this.metadata.name
    project          = local.has_project ? meshstack_project.this.metadata.name : ""
    tenant_building_block = (local.has_project && var.tenant_building_block != null
    ? meshstack_building_block.tenant.metadata.uuid : "")
  }

  provisioner "local-exec" {
    when    = destroy
    command = self.input.destroy_contents ? "bash ${path.module}/destroy-workspace-contents.sh" : "true"

    environment = {
      WORKSPACE                    = self.input.workspace
      KEEP_PROJECT                 = self.input.project
      KEEP_BUILDING_BLOCK          = self.input.tenant_building_block
      MESHSTACK_SKIP_VERSION_CHECK = "true"
    }
  }
}
