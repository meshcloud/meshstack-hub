# IONOS Cloud Datacenter – Backplane

This module creates what the IONOS Cloud Datacenter building block needs inside an IONOS Cloud
contract: **a contract administrator user** that the building block authenticates as, with a
generated password.

## Why an administrator with a password

- Only contract administrators can create users and add them to groups. The building block does
  both, so a user with a narrower group privilege is not enough.
- IONOS Cloud has no workload identity federation for meshStack's runner, so the building block
  needs a static credential. The `ionoscloud` provider and the Cloud API accept username and
  password, and the password, unlike an API token, does not expire.
- `force_sec_auth` is off, because the building block cannot answer a second factor.

## The service user can't be recreated with the same email

Deleting an IONOS Cloud user only disables it and keeps its email reserved, see the
[platform README](../../README.md#deleting-a-user-keeps-their-email-reserved). The user therefore
carries `prevent_destroy`. Use an email that serves no other purpose, such as a plus address of
the platform team's mailbox.

## Prerequisites

Credentials of an IONOS Cloud contract administrator to apply this module, in the `IONOS_USERNAME`
and `IONOS_PASSWORD` or `IONOS_TOKEN` environment variables.

## Usage

```hcl
module "datacenter_backplane" {
  source = "github.com/meshcloud/meshstack-hub//modules/ionos/datacenter/backplane?ref=main"

  service_user_email = "platform-team+ionos-meshstack@example.com"
}
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_ionoscloud"></a> [ionoscloud](#requirement\_ionoscloud) | >= 6.7.0, < 7.0.0 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.6.0, < 4.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ionoscloud_user.service_user](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/user) | resource |
| [random_password.service_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_service_user_email"></a> [service\_user\_email](#input\_service\_user\_email) | Email address of the IONOS Cloud user the building blocks authenticate as. Pick one that is never needed for anything else: a deleted IONOS Cloud user keeps its email reserved. | `string` | n/a | yes |
| <a name="input_service_user_first_name"></a> [service\_user\_first\_name](#input\_service\_user\_first\_name) | First name of the service user, shown in the user list of the contract. | `string` | `"meshStack"` | no |
| <a name="input_service_user_last_name"></a> [service\_user\_last\_name](#input\_service\_user\_last\_name) | Last name of the service user, shown in the user list of the contract. | `string` | `"Building Blocks"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_password"></a> [password](#output\_password) | Password of the IONOS Cloud user the building blocks authenticate as. |
| <a name="output_username"></a> [username](#output\_username) | Username (email) of the IONOS Cloud user the building blocks authenticate as. |
<!-- END_TF_DOCS -->
