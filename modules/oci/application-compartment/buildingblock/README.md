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
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3.0 |
| <a name="requirement_meshstack"></a> [meshstack](#requirement\_meshstack) | >= 0.29.1, < 0.30 |
| <a name="requirement_oci"></a> [oci](#requirement\_oci) | >= 7.32.0, < 10 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [oci_identity_compartment.application](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_compartment) | resource |
| [oci_identity_group.admins](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_group) | resource |
| [oci_identity_group.readers](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_group) | resource |
| [oci_identity_group.users](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_group) | resource |
| [oci_identity_policy.application](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_policy) | resource |
| [oci_identity_user_group_membership.admins](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_user_group_membership) | resource |
| [oci_identity_user_group_membership.readers](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_user_group_membership) | resource |
| [oci_identity_user_group_membership.users](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_user_group_membership) | resource |
| [meshstack_project.project](https://registry.terraform.io/providers/meshcloud/meshstack/latest/docs/data-sources/project) | data source |
| [oci_identity_users.all_users](https://registry.terraform.io/providers/oracle/oci/latest/docs/data-sources/identity_users) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_foundation"></a> [foundation](#input\_foundation) | Foundation name prefix | `string` | n/a | yes |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | Project identifier (e.g., application name) | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | OCI region identifier (e.g., eu-frankfurt-1, us-ashburn-1) | `string` | n/a | yes |
| <a name="input_tag_relations"></a> [tag\_relations](#input\_tag\_relations) | YAML configuration for tag-based compartment mapping | `string` | `"# meshStack tag names to read\ntag_names:\n  environment: \"Environment\"\n  landing_zone: \"landingzone_family\"\n\n# Landing zone configurations\nlanding_zones:\n  # Sandbox: single compartment for all environments\n  sandbox:\n    compartment_id: \"ocid1.compartment.oc1..aaaaaaaa...sandbox\"\n\n  # Cloud-native: per-environment compartments\n  cloud-native:\n    environments:\n      dev:\n        compartment_id: \"ocid1.compartment.oc1..aaaaaaaa...cloudnative-dev\"\n      qa:\n        compartment_id: \"ocid1.compartment.oc1..aaaaaaaa...cloudnative-qa\"\n      test:\n        compartment_id: \"ocid1.compartment.oc1..aaaaaaaa...cloudnative-test\"\n      prod:\n        compartment_id: \"ocid1.compartment.oc1..aaaaaaaa...cloudnative-prod\"\n\n# Fallback if no match\ndefault_compartment_id: \"ocid1.compartment.oc1..aaaaaaaa...default\"\n"` | no |
| <a name="input_tenancy_ocid"></a> [tenancy\_ocid](#input\_tenancy\_ocid) | OCID of the OCI tenancy | `string` | n/a | yes |
| <a name="input_users"></a> [users](#input\_users) | List of users from authoritative system | <pre>list(object({<br/>    meshIdentifier = string<br/>    username       = string<br/>    firstName      = string<br/>    lastName       = string<br/>    email          = string<br/>    euid           = string<br/>    roles          = list(string)<br/>  }))</pre> | `[]` | no |
| <a name="input_workspace_id"></a> [workspace\_id](#input\_workspace\_id) | Workspace identifier (e.g., team name or business unit) | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_admin_group_id"></a> [admin\_group\_id](#output\_admin\_group\_id) | OCID of the admins group |
| <a name="output_admin_group_name"></a> [admin\_group\_name](#output\_admin\_group\_name) | Name of the admins group |
| <a name="output_compartment_id"></a> [compartment\_id](#output\_compartment\_id) | OCID of the created application compartment |
| <a name="output_compartment_name"></a> [compartment\_name](#output\_compartment\_name) | Name of the created application compartment |
| <a name="output_console_url"></a> [console\_url](#output\_console\_url) | OCI Console URL for direct access to the compartment |
| <a name="output_policy_id"></a> [policy\_id](#output\_policy\_id) | OCID of the access policy |
| <a name="output_reader_group_id"></a> [reader\_group\_id](#output\_reader\_group\_id) | OCID of the readers group |
| <a name="output_reader_group_name"></a> [reader\_group\_name](#output\_reader\_group\_name) | Name of the readers group |
| <a name="output_user_group_id"></a> [user\_group\_id](#output\_user\_group\_id) | OCID of the users group |
| <a name="output_user_group_name"></a> [user\_group\_name](#output\_user\_group\_name) | Name of the users group |
<!-- END_TF_DOCS -->
