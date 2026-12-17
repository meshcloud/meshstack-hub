locals {
  datacenter_name = join("-", compact([var.datacenter_name_prefix, var.workspace_identifier, var.project_identifier]))

  # What each meshStack project role may do. Group privileges apply contract-wide, the share limits
  # them to this datacenter. Nobody gets create_datacenter: a team's datacenter is this one.
  roles = {
    admin = {
      privileged      = true
      edit_privilege  = true
      share_privilege = true
    }
    user = {
      privileged      = true
      edit_privilege  = true
      share_privilege = false
    }
    reader = {
      privileged      = false
      edit_privilege  = false
      share_privilege = false
    }
  }

  members = {
    for role in keys(local.roles) : role => [for u in var.users : u.email if contains(u.roles, role)]
  }
}

resource "ionoscloud_datacenter" "this" {
  name        = local.datacenter_name
  location    = var.location
  description = "Managed by meshStack for project ${var.project_identifier} in workspace ${var.workspace_identifier}."
}

# The pre-run script created every user that was missing, so a failing lookup means it could not.
data "ionoscloud_user" "member" {
  for_each = toset(var.users[*].email)

  email = each.value
}

resource "ionoscloud_group" "this" {
  for_each = local.roles

  name     = "${local.datacenter_name}-${each.key}"
  user_ids = [for email in local.members[each.key] : data.ionoscloud_user.member[email].id]

  create_datacenter   = false
  create_snapshot     = each.value.privileged
  reserve_ip          = each.value.privileged
  access_activity_log = true
  create_pcc          = each.value.privileged
  # Lets every member hold an S3 key. It reaches no bucket by itself: a non-admin's key gets only
  # what a bucket policy grants it, as ionos/storage-bucket does per meshStack role.
  s3_privilege                   = true
  create_backup_unit             = each.value.privileged
  create_internet_access         = each.value.privileged
  create_k8s_cluster             = each.value.privileged
  create_flow_log                = each.value.privileged
  access_and_manage_monitoring   = each.value.privileged
  access_and_manage_certificates = each.value.privileged
  manage_dbaas                   = each.value.privileged
}

# One share per role, created one after another: the IONOS API answers concurrent shares of the same
# datacenter with a 500, so only one of them succeeds per apply.
resource "ionoscloud_share" "admin" {
  group_id        = ionoscloud_group.this["admin"].id
  resource_id     = ionoscloud_datacenter.this.id
  edit_privilege  = local.roles.admin.edit_privilege
  share_privilege = local.roles.admin.share_privilege
}

resource "ionoscloud_share" "user" {
  group_id        = ionoscloud_group.this["user"].id
  resource_id     = ionoscloud_datacenter.this.id
  edit_privilege  = local.roles.user.edit_privilege
  share_privilege = local.roles.user.share_privilege

  depends_on = [ionoscloud_share.admin]
}

resource "ionoscloud_share" "reader" {
  group_id        = ionoscloud_group.this["reader"].id
  resource_id     = ionoscloud_datacenter.this.id
  edit_privilege  = local.roles.reader.edit_privilege
  share_privilege = local.roles.reader.share_privilege

  depends_on = [ionoscloud_share.user]
}

# The service building blocks' user, who is no administrator, reaches only the datacenters shared
# with its group.
resource "ionoscloud_share" "services" {
  for_each = toset(var.service_group_ids)

  group_id        = each.value
  resource_id     = ionoscloud_datacenter.this.id
  edit_privilege  = true
  share_privilege = false

  depends_on = [ionoscloud_share.reader]
}
