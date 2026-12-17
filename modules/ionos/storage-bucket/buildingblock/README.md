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
<!-- END_TF_DOCS -->
