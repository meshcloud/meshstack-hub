---
name: IONOS Cloud Datacenter
supportedPlatforms:
  - ionos
description: Creates an IONOS Cloud virtual datacenter with one group per meshStack project role, and the IONOS Cloud users of the project's members.
---

# IONOS Cloud Datacenter Building Block

Creates an IONOS Cloud virtual datacenter named `<prefix>-<workspace>-<project>` (the prefix is
optional), one group per meshStack project role (`admin`, `user`, `reader`) and a share that grants
each group access to the datacenter.

## Users

The pre-run script `prerun.py` creates the IONOS Cloud user of every project member who doesn't
have one yet, with a random password nobody learns. Members set their own password through
*Forgot password* at the DCD login. Terraform then only looks the users up and sets the groups'
members.

No run ever deletes a user. A member who leaves the project only leaves its groups. See the
[platform README](../../README.md) for why: IONOS Cloud keeps a deleted user's email reserved, and
its identity federation doesn't create users.

The script compares emails case-insensitively. A user whose email in IONOS Cloud differs from
meshStack's only in case is not created twice, but the provider's lookup may then not find it.

## Roles

| meshStack role | Group privileges | Share on the datacenter |
|---|---|---|
| `admin` | create snapshots, IPs, PCCs, object storage, backups, internet access, Kubernetes, flow logs, monitoring, certificates, DBaaS | edit and share |
| `user` | same as `admin` | edit |
| `reader` | activity log, S3 keys | read |

Group privileges apply contract-wide. An S3 key reaches only the buckets whose policy names its
user, so every role may hold one. The share limits what members can see and change to this
datacenter.

## Authentication

The provider and the pre-run script sign in as a contract administrator with `IONOS_USERNAME` and
`IONOS_PASSWORD`. Only administrators can create users and manage groups, and IONOS Cloud has no
workload identity federation, so the integration stores the password as a sensitive input. A
password, unlike an API token, does not expire. Two-factor authentication must be off for the
administrator, or the API rejects its password.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_ionoscloud"></a> [ionoscloud](#requirement\_ionoscloud) | >= 6.7.0, < 7.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ionoscloud_datacenter.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/datacenter) | resource |
| [ionoscloud_group.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/group) | resource |
| [ionoscloud_share.admin](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/share) | resource |
| [ionoscloud_share.reader](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/share) | resource |
| [ionoscloud_share.services](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/share) | resource |
| [ionoscloud_share.user](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/share) | resource |
| [ionoscloud_user.member](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/data-sources/user) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_datacenter_name_prefix"></a> [datacenter\_name\_prefix](#input\_datacenter\_name\_prefix) | Prefix of the datacenter name, e.g. to tell apart the datacenters of several meshStack instances in one contract. Empty for none. | `string` | `""` | no |
| <a name="input_location"></a> [location](#input\_location) | IONOS Cloud location the datacenter is created in, e.g. `de/fra` or `de/txl`. | `string` | n/a | yes |
| <a name="input_project_identifier"></a> [project\_identifier](#input\_project\_identifier) | meshStack project identifier, the last part of the datacenter name. | `string` | n/a | yes |
| <a name="input_service_group_ids"></a> [service\_group\_ids](#input\_service\_group\_ids) | IONOS Cloud groups the datacenter is also shared with, with edit privilege, so that service building blocks can sign in as a user who is no administrator. | `list(string)` | n/a | yes |
| <a name="input_users"></a> [users](#input\_users) | Project users and their meshStack roles. The pre-run script creates every one that doesn't exist in IONOS Cloud yet. | <pre>list(object({<br/>    meshIdentifier = string<br/>    username       = string<br/>    firstName      = string<br/>    lastName       = string<br/>    email          = string<br/>    euid           = string<br/>    roles          = list(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_workspace_identifier"></a> [workspace\_identifier](#input\_workspace\_identifier) | meshStack workspace identifier, the part of the datacenter name after the prefix. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_datacenter_id"></a> [datacenter\_id](#output\_datacenter\_id) | ID of the datacenter, the platform tenant ID of the meshStack tenant. |
| <a name="output_datacenter_name"></a> [datacenter\_name](#output\_datacenter\_name) | Name of the datacenter. |
| <a name="output_dcd_url"></a> [dcd\_url](#output\_dcd\_url) | Where project users sign in to the Data Center Designer. |
| <a name="output_summary"></a> [summary](#output\_summary) | Markdown summary shown in meshPanel after the run. |
<!-- END_TF_DOCS -->
