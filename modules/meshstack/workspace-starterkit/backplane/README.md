# meshStack Workspace Starterkit — Backplane

Creates the automation principal the building block authenticates with: one admin-scoped meshStack
API key, owned by the workspace that deploys the starterkit.

## Why an admin-scoped key

The building block creates a workspace, a payment method, a project, a tenant and two role
bindings. Those need `ADM_*` permissions — the payment method endpoints have no workspace-scoped
`SAVE` at all — and meshStack never grants a run's own ephemeral token one, whatever the definition
declares. So the block acts as this key, which the definition hands to every run as
`MESHSTACK_API_KEY` and `MESHSTACK_API_SECRET`.

A per-run key would not do: it would be gone before the run that tears an expired workspace down,
weeks later. So every run of every building block of the definition uses this one key.

The permission list is the `permissions` local in [main.tf](main.tf). `meshstack_integration.tf`
adds more for `tenant_building_block` and for `enable_destroy_contents`. If an instance
needs more still, add them through `additional_api_key_permissions`, which needs no hub release.

## What the applying identity needs

This module configures no provider, so whoever applies it authenticates `meshstack` themselves.
That credential needs `ADM_APIKEY_SAVE` and `ADM_APIKEY_DELETE`, plus every permission in
`main.tf` — a key cannot be granted more than its creator holds.

## The key never expires by default

With `api_key_lifetime_days` unset, the key has no expiry, so the runs that clean up expired
workspaces keep working without anyone re-applying the backplane.

Set `api_key_lifetime_days` where policy requires an expiry. An instance can cap how far out it may
sit, and then answers a key without expiry, or with a later one, with a 409 that names its maximum. `time_rotating` then rolls
the expiry forward on the first apply past half the lifetime, and each roll rotates the client
secret, which the definition picks up in the same apply. Past the expiry every run fails to
authenticate, including the cleanup runs, and nobody may notice.

## Destroying it

Destroying the backplane deletes the key, which breaks every building block still pointing at it.
Destroy the building blocks first.
<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_meshstack"></a> [meshstack](#requirement\_meshstack) | >= 0.29.1, < 0.30 |
| <a name="requirement_time"></a> [time](#requirement\_time) | >= 0.14.0, < 0.15 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [meshstack_api_key.automation](https://registry.terraform.io/providers/meshcloud/meshstack/latest/docs/resources/api_key) | resource |
| [time_rotating.api_key](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/rotating) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_additional_api_key_permissions"></a> [additional\_api\_key\_permissions](#input\_additional\_api\_key\_permissions) | Permissions to add to the ones the building block is known to need (see the `permissions` local in main.tf). An escape hatch for an instance whose configuration needs more — e.g. `ADM_USER_LIST` where resolving the owner's username requires it — so a deployment is not blocked on a hub release. | `list(string)` | `[]` | no |
| <a name="input_api_key_display_name"></a> [api\_key\_display\_name](#input\_api\_key\_display\_name) | Display name of the API key, as it appears in the owning workspace's API key list. Give each deployment its own name if an instance runs several flavours of this starterkit. | `string` | `"meshstack-workspace-starterkit"` | no |
| <a name="input_api_key_lifetime_days"></a> [api\_key\_lifetime\_days](#input\_api\_key\_lifetime\_days) | How long the API key is valid. meshStack requires an expiry and caps how far out it may sit, so this cannot be turned off — an instance that caps it lower than this answers the apply with a 409 naming its maximum. The expiry rolls forward on the first apply past half this many days, so a deployment applying at least that often keeps the key alive; past the expiry every run of this building block fails to authenticate, cleanup runs included. | `number` | `90` | no |
| <a name="input_meshstack_workspace_identifier"></a> [meshstack\_workspace\_identifier](#input\_meshstack\_workspace\_identifier) | Identifier of the meshStack workspace that owns the API key. The key's permissions are admin-scoped, so this decides who administers the key, not what it can reach. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_api_key_client_id"></a> [api\_key\_client\_id](#output\_api\_key\_client\_id) | Client id of the API key. Wire into the building block definition as the `MESHSTACK_API_KEY` environment input. |
| <a name="output_api_key_client_secret"></a> [api\_key\_client\_secret](#output\_api\_key\_client\_secret) | Client secret of the API key. Wire into the building block definition as the `MESHSTACK_API_SECRET` environment input, as a sensitive one. |
<!-- END_TF_DOCS -->
