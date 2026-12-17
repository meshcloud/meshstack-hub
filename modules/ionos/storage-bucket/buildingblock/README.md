---
name: IONOS Cloud Object Storage Bucket
supportedPlatforms:
  - ionos
description: Creates a contract-owned IONOS Object Storage bucket whose policy grants the meshStack project's members access by role.
# The credentials of a contract administrator arrive as static inputs; only an administrator's S3 key
# can create a bucket the contract owns. The integration creates that key, so there is no backplane.
requiresBackplane: false
---

# IONOS Cloud Object Storage Bucket Building Block

Creates a bucket in a contract-owned IONOS Object Storage region, `eu-central-4` (Frankfurt) by
default, and a bucket policy that grants the project's members access by their meshStack role:
`admin` and `user` read and write objects, `reader` reads them. Deleting the building block deletes
the bucket with all its objects.

## Access

In a contract-owned region the contract owns every bucket. Its administrators have access to all
of them, and a bucket policy cannot restrict them: their keys all act as the principal
`arn:aws:iam:::user/<contract>`. Every other user of the contract has access to no bucket unless a
policy names them as `arn:aws:iam:::user/<contract>:<user-uuid>`; the *Use Object Storage*
privilege alone grants no bucket, but lets a user list the names of all of them. IONOS matches a policy against
the user, never against one of their keys. So a bucket is private to its project's members, and the
building block hands out no credentials: each member generates keys of their own in the DCD, which
needs the *Use Object Storage* privilege. [`ionos/datacenter`](../../datacenter) gives it to the
project's admin and user groups, not to its reader group.

The pre-run script `prerun.py` looks up the IONOS Cloud user of every member and writes them to
`ionos_users.json`, which the policy is rendered from. A member without a user, because the
datacenter building block hasn't created it yet, is listed in the summary and gets access with the
first run after it exists. A member who is an administrator needs no grant and gets none. A project
without such members gets no policy, since IONOS rejects an empty one. Every run renders the policy
from the current members, so a membership change takes effect with the run meshStack starts for it.

Run `./prerun.py < run.json` with `IONOS_USERNAME` and `IONOS_PASSWORD` set to create the file
outside meshStack; `run.json` is the building block run as meshStack passes it on stdin.

## Authentication

The provider signs in to the Cloud API with `IONOS_USERNAME` and `IONOS_PASSWORD` of a contract
administrator, as in [`ionos/datacenter`](../../datacenter), and reads the contract number there.
The bucket and its policy are created through the S3 API with an S3 key of the same administrator,
which the integration creates once with `ionoscloud_s3_key` and passes as the sensitive inputs
`admin_s3_access_key` and `admin_s3_secret_key`. The Object Storage management API, which creates
contract access keys, accepts no password, only a token; the Cloud API's S3 keys work in
contract-owned regions too and need none. A user can hold five S3 keys.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_ionoscloud"></a> [ionoscloud](#requirement\_ionoscloud) | >= 6.7.44, < 7 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ionoscloud_s3_bucket.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/s3_bucket) | resource |
| [ionoscloud_s3_bucket_policy.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/s3_bucket_policy) | resource |
| [ionoscloud_contracts.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/data-sources/contracts) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_admin_s3_access_key"></a> [admin\_s3\_access\_key](#input\_admin\_s3\_access\_key) | S3 key ID of a contract administrator, which creates the bucket and its policy. | `string` | n/a | yes |
| <a name="input_admin_s3_secret_key"></a> [admin\_s3\_secret\_key](#input\_admin\_s3\_secret\_key) | Secret of `admin_s3_access_key`. | `string` | n/a | yes |
| <a name="input_bucket_name"></a> [bucket\_name](#input\_bucket\_name) | Name of the bucket, unique across all IONOS Object Storage. | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | Contract-owned IONOS Object Storage region of the bucket: `eu-central-4` (Frankfurt), `eu-central-3` (Berlin) or `us-central-1` (Lenexa). | `string` | n/a | yes |
| <a name="input_users"></a> [users](#input\_users) | Project users and their meshStack roles. `admin` and `user` get read and write access to the bucket, `reader` read access. | <pre>list(object({<br/>    meshIdentifier = string<br/>    username       = string<br/>    firstName      = string<br/>    lastName       = string<br/>    email          = string<br/>    euid           = string<br/>    roles          = list(string)<br/>  }))</pre> | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_bucket_name"></a> [bucket\_name](#output\_bucket\_name) | Name of the bucket. |
| <a name="output_bucket_url_path_style"></a> [bucket\_url\_path\_style](#output\_bucket\_url\_path\_style) | Path-style URL of the bucket. |
| <a name="output_bucket_url_virtual_hosted_style"></a> [bucket\_url\_virtual\_hosted\_style](#output\_bucket\_url\_virtual\_hosted\_style) | Virtual-hosted-style URL of the bucket. |
| <a name="output_dcd_url"></a> [dcd\_url](#output\_dcd\_url) | Where members sign in to generate their Object Storage keys and browse the bucket. |
| <a name="output_endpoint"></a> [endpoint](#output\_endpoint) | S3 endpoint of the region. |
| <a name="output_region"></a> [region](#output\_region) | Object Storage region of the bucket, the region an S3 client signs its requests for. |
| <a name="output_summary"></a> [summary](#output\_summary) | Markdown summary shown in meshPanel after the run. |
<!-- END_TF_DOCS -->
