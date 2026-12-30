# OCI Application Compartment – Backplane

This module sets up what the OCI Application Compartment building block needs in an OCI tenancy:

- **An IAM user with an API key**, which the building block signs in as. It can use API keys and
  nothing else, so it never signs in to the console.
- **A group with a policy at the tenancy root.** The group may manage compartments and policies in
  each parent compartment, manage groups in the tenancy, since IAM groups only exist at its root,
  and use users, which adding a project member to a group needs.

## Why a static credential

Workload identity federation would not remove the static secret: OCI exchanges an external token
only for an OAuth confidential app that authenticates with its client secret, unless the caller runs
on OCI compute, which the building block runner does not
([token exchange](https://docs.oracle.com/en-us/iaas/Content/Identity/api-getstarted/json_web_token_exchange.htm)).
So the building block needs an API key. The private key lands in this module's state and reaches meshStack as a sensitive static
input of the definition.

## Prerequisites

Apply it with an OCI identity that may create users, groups and policies in the tenancy, such as a
member of the `Administrators` group. Tenancies with identity domains require an email for every
user: pass `email`.

## Usage

```hcl
module "backplane" {
  source = "github.com/meshcloud/meshstack-hub//modules/oci/application-compartment/backplane?ref=main"

  tenancy_ocid           = "ocid1.tenancy.oc1..example"
  name                   = "mesh-oci-compartment"
  parent_compartment_ids = ["ocid1.compartment.oc1..example"]
}
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_oci"></a> [oci](#requirement\_oci) | >= 7.32.0, < 10 |
| <a name="requirement_time"></a> [time](#requirement\_time) | >= 0.14.0, < 0.15 |
| <a name="requirement_tls"></a> [tls](#requirement\_tls) | >= 4.0.0, < 5 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [oci_identity_api_key.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_api_key) | resource |
| [oci_identity_group.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_group) | resource |
| [oci_identity_policy.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_policy) | resource |
| [oci_identity_user.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_user) | resource |
| [oci_identity_user_capabilities_management.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_user_capabilities_management) | resource |
| [oci_identity_user_group_membership.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_user_group_membership) | resource |
| [time_sleep.wait_for_iam](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/sleep) | resource |
| [tls_private_key.this](https://registry.terraform.io/providers/hashicorp/tls/latest/docs/resources/private_key) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_email"></a> [email](#input\_email) | Email of the user. Identity domains require one; null where the tenancy accepts users without. | `string` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the user and its group, unique in the tenancy. | `string` | n/a | yes |
| <a name="input_parent_compartment_ids"></a> [parent\_compartment\_ids](#input\_parent\_compartment\_ids) | OCIDs of every compartment the building block creates compartments in. | `list(string)` | n/a | yes |
| <a name="input_tenancy_ocid"></a> [tenancy\_ocid](#input\_tenancy\_ocid) | OCID of the OCI tenancy. The user and its group live at its root. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_fingerprint"></a> [fingerprint](#output\_fingerprint) | Fingerprint of the user's API key. |
| <a name="output_private_key"></a> [private\_key](#output\_private\_key) | PEM private key of the user's API key. |
| <a name="output_user_ocid"></a> [user\_ocid](#output\_user\_ocid) | OCID of the user the building block signs in as. |
<!-- END_TF_DOCS -->
