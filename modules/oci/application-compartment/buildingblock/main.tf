data "oci_identity_users" "all_users" {
  compartment_id = var.tenancy_ocid
}

locals {
  landing_zone = var.parent_compartments[var.landing_zone]

  environment = var.environment == null || length(var.environment) == 0 ? null : lower(var.environment[0])

  # A landing zone without a compartment for the environment takes its own.
  parent_compartment_id = coalesce(
    local.environment == null ? null : lookup(local.landing_zone.environments, local.environment, null),
    local.landing_zone.compartment_id,
  )

  compartment_name = "${var.compartment_name_prefix}-${var.workspace_identifier}-${var.project_identifier}"

  # Users sign in through the tenancy's identity provider, which creates the OCI user. A project
  # member without one yet is skipped and joins the group on the next run.
  user_ocids = { for user in data.oci_identity_users.all_users.users : lower(user.email) => user.id if user.email != null }

  # The highest of the member's roles decides the one group they join.
  role_of = {
    for user in var.users : lower(user.email) => (
      contains(user.roles, "admin") ? "admins" : contains(user.roles, "user") ? "users" : "readers"
    )
    if contains(keys(local.user_ocids), lower(user.email))
  }

  groups = toset(["readers", "users", "admins"])

  group_rows = join("\n", [
    for key in ["admins", "users", "readers"] :
    "| `${oci_identity_group.this[key].name}` | ${length([for email, role in local.role_of : email if role == key])} |"
  ])

  console_url = "https://cloud.oracle.com/identity/compartments/${oci_identity_compartment.application.id}?region=${var.region}"
}

resource "oci_identity_compartment" "application" {
  compartment_id = local.parent_compartment_id
  name           = local.compartment_name
  description    = "Application compartment for ${var.workspace_identifier}/${var.project_identifier} [${var.landing_zone}${local.environment != null ? "/${local.environment}" : ""}]"

  # Deleting the meshStack tenant deletes the compartment. OCI refuses while it still holds resources.
  enable_delete = true
}

resource "oci_identity_group" "this" {
  for_each = local.groups

  compartment_id = var.tenancy_ocid
  name           = "${local.compartment_name}-${each.key}"
  description    = "${title(trimsuffix(each.key, "s"))} access to compartment ${local.compartment_name}"
}

resource "oci_identity_user_group_membership" "this" {
  for_each = local.role_of

  group_id = oci_identity_group.this[each.value].id
  user_id  = local.user_ocids[each.key]
}

resource "oci_identity_policy" "application" {
  compartment_id = oci_identity_compartment.application.id
  name           = "${local.compartment_name}-policy"
  description    = "Access of the project groups to compartment ${local.compartment_name}"

  statements = [
    "Allow group ${oci_identity_group.this["readers"].name} to read all-resources in compartment id ${oci_identity_compartment.application.id}",
    "Allow group ${oci_identity_group.this["users"].name} to read all-resources in compartment id ${oci_identity_compartment.application.id}",
    "Allow group ${oci_identity_group.this["users"].name} to manage instance-family in compartment id ${oci_identity_compartment.application.id}",
    "Allow group ${oci_identity_group.this["users"].name} to manage virtual-network-family in compartment id ${oci_identity_compartment.application.id}",
    "Allow group ${oci_identity_group.this["users"].name} to manage volume-family in compartment id ${oci_identity_compartment.application.id}",
    "Allow group ${oci_identity_group.this["users"].name} to manage object-family in compartment id ${oci_identity_compartment.application.id}",
    "Allow group ${oci_identity_group.this["users"].name} to manage load-balancers in compartment id ${oci_identity_compartment.application.id}",
    "Allow group ${oci_identity_group.this["admins"].name} to manage all-resources in compartment id ${oci_identity_compartment.application.id}",
  ]
}
