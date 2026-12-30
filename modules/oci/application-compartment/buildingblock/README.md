---
name: OCI Application Compartment
supportedPlatforms:
  - oci
description: Creates the OCI compartment behind a meshStack project, with one IAM group per project role and a policy granting each group access to the compartment.
---

# OCI Application Compartment

Creates the compartment of a meshStack tenant on an OCI custom platform. Its OCID becomes the
tenant's platform tenant ID, so the landing zone runs it as a mandatory building block.

## Placement

One definition serves every landing zone of the platform. The building block reads its tenant's
landing zone through a `LANDING_ZONE_IDENTIFIER` input and looks up the parent compartment in
`parent_compartments`. A landing zone may name a compartment per environment; the first value of
the project's environment tag then picks it, and a project without a matching value lands in the
landing zone's own compartment.

The compartment is named `<prefix>-<workspace>-<project>`.

## Access

Three IAM groups at the tenancy root, `<compartment>-readers`, `-users` and `-admins`, get a policy
on the compartment. Every project member joins the group of their highest meshStack role. Members
are matched to OCI users by email, so a member who has never signed in to OCI is skipped and joins
on the next run.

## Authentication

The OCI provider signs in with an API key of an OCI user, passed as the `OCI_USER_OCID`,
`OCI_FINGERPRINT` and `OCI_PRIVATE_KEY` environment variables. The user needs to manage
compartments, groups and policies below the parent compartments, and to read users in the tenancy.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_oci"></a> [oci](#requirement\_oci) | >= 7.32.0, < 10 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [oci_identity_compartment.application](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_compartment) | resource |
| [oci_identity_group.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_group) | resource |
| [oci_identity_policy.application](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_policy) | resource |
| [oci_identity_user_group_membership.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_user_group_membership) | resource |
| [oci_identity_users.all_users](https://registry.terraform.io/providers/oracle/oci/latest/docs/data-sources/identity_users) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_compartment_name_prefix"></a> [compartment\_name\_prefix](#input\_compartment\_name\_prefix) | Prefix of the compartment name, which is `<prefix>-<workspace>-<project>`. | `string` | n/a | yes |
| <a name="input_environment"></a> [environment](#input\_environment) | Values of the project's environment tag. Only the first one counts. | `list(string)` | `null` | no |
| <a name="input_landing_zone"></a> [landing\_zone](#input\_landing\_zone) | Identifier of the landing zone of the tenant the compartment is created for. | `string` | n/a | yes |
| <a name="input_parent_compartments"></a> [parent\_compartments](#input\_parent\_compartments) | Parent compartment per meshStack landing zone, keyed by the landing zone identifier.<br/>`compartment_id`: where the compartments of the landing zone's projects go.<br/>`environments`: per lowercase value of the project's environment tag, a compartment that replaces<br/>`compartment_id` for the projects carrying it. | <pre>map(object({<br/>    compartment_id = string<br/>    environments   = optional(map(string), {})<br/>  }))</pre> | n/a | yes |
| <a name="input_project_identifier"></a> [project\_identifier](#input\_project\_identifier) | Last part of the compartment name. | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | OCI region the console link of the compartment opens, e.g. `eu-frankfurt-1`. | `string` | n/a | yes |
| <a name="input_tenancy_ocid"></a> [tenancy\_ocid](#input\_tenancy\_ocid) | OCID of the OCI tenancy. The IAM groups of every compartment live at its root. | `string` | n/a | yes |
| <a name="input_users"></a> [users](#input\_users) | Project users with role assignments from meshStack. | <pre>list(object({<br/>    meshIdentifier = string<br/>    username       = string<br/>    firstName      = string<br/>    lastName       = string<br/>    email          = string<br/>    euid           = string<br/>    roles          = list(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_workspace_identifier"></a> [workspace\_identifier](#input\_workspace\_identifier) | Part of the compartment name after the prefix. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_compartment_id"></a> [compartment\_id](#output\_compartment\_id) | OCID of the application compartment, the platform tenant ID of the meshStack tenant. |
| <a name="output_compartment_name"></a> [compartment\_name](#output\_compartment\_name) | Name of the application compartment. |
| <a name="output_console_url"></a> [console\_url](#output\_console\_url) | OCI Console page of the compartment. |
| <a name="output_group_names"></a> [group\_names](#output\_group\_names) | Names of the IAM groups, keyed `readers`, `users` and `admins`. |
| <a name="output_summary"></a> [summary](#output\_summary) | Markdown summary shown in meshPanel after the run. |
<!-- END_TF_DOCS -->
