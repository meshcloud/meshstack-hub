resource "oci_identity_user" "this" {
  compartment_id = var.tenancy_ocid
  name           = var.name
  description    = "meshStack building block that creates the compartments of meshStack projects"
  email          = var.email
}

# API-key only: the building block never signs in to the console.
resource "oci_identity_user_capabilities_management" "this" {
  user_id = oci_identity_user.this.id

  can_use_api_keys             = true
  can_use_auth_tokens          = false
  can_use_console_password     = false
  can_use_customer_secret_keys = false
  can_use_smtp_credentials     = false
}

resource "oci_identity_group" "this" {
  compartment_id = var.tenancy_ocid
  name           = var.name
  description    = "Permissions of the meshStack compartment building block"
}

resource "oci_identity_user_group_membership" "this" {
  group_id = oci_identity_group.this.id
  user_id  = oci_identity_user.this.id
}

# A static key, because workload identity federation would not remove the static secret: OCI's
# token exchange for an external JWT authenticates an OAuth confidential app with its client secret,
# unless the caller runs on OCI compute, which a building block runner does not. See
# https://docs.oracle.com/en-us/iaas/Content/Identity/api-getstarted/json_web_token_exchange.htm
# and `token_exchange_auth` of the provider's `WorkloadIdentityFederation` auth.
resource "tls_private_key" "this" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "oci_identity_api_key" "this" {
  user_id   = oci_identity_user.this.id
  key_value = tls_private_key.this.public_key_pem
}

resource "oci_identity_policy" "this" {
  compartment_id = var.tenancy_ocid
  name           = var.name
  description    = "Lets the meshStack compartment building block manage project compartments and their access"

  # IAM groups exist at the tenancy root only, so the building block manages groups tenancy-wide.
  # Adding a user to a group also needs the user side of the membership.
  statements = concat(
    [
      "Allow group ${oci_identity_group.this.name} to manage groups in tenancy",
      "Allow group ${oci_identity_group.this.name} to use users in tenancy",
    ],
    flatten([
      for id in distinct(var.parent_compartment_ids) : [
        "Allow group ${oci_identity_group.this.name} to manage compartments in compartment id ${id}",
        "Allow group ${oci_identity_group.this.name} to manage policies in compartment id ${id}",
      ]
    ]),
  )
}

# A new API key, membership or policy takes a while to take effect: a building block run that starts
# right after them is answered 401. So hold the credentials back until then.
resource "time_sleep" "wait_for_iam" {
  depends_on = [
    oci_identity_api_key.this,
    oci_identity_user_group_membership.this,
    oci_identity_policy.this,
  ]

  create_duration = "90s"
}
