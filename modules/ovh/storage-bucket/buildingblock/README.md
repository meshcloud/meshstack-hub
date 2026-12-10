---
name: OVHcloud Object Storage Bucket
supportedPlatforms:
  - ovh
# The credential is the classic OVHcloud API credential of the OVHcloud Project building block,
# created by hand, so a backplane has nothing to set up.
requiresBackplane: false
description: |
  Creates an encrypted S3 Object Storage bucket in an OVHcloud Public Cloud project, owned by a user that may access only that bucket.
---

# OVHcloud Object Storage Bucket Building Block

Creates an S3 Object Storage bucket in the OVHcloud Public Cloud project of the tenant it is ordered
on, encrypted with `AES256` and optionally versioned. The bucket belongs to a Public Cloud user the
building block creates with the `objectstore_operator` role, and whose S3 policy allows this bucket
only. OVHcloud creates S3 credentials for this user by itself, and the application team reads them
in the Control Panel (Object Storage, Users), so no key passes through meshStack or the Terraform
state.

The project ID comes from the tenant's platform tenant ID, which the OVHcloud Project building block
sets. The default bucket name is derived from the project's description plus a random suffix.

The provider cannot empty a bucket. OVHcloud keeps a bucket that still holds objects in `DELETING`,
so a destroy would time out after 20 minutes. The pre-run script `prerun.sh` therefore lists the
bucket, old versions included, on `DESTROY` and fails right away if it is not empty. On `APPLY` it
does nothing, because the listing reads every page of the bucket.

## Authentication

The provider reads `OVH_APPLICATION_KEY`, `OVH_APPLICATION_SECRET` and `OVH_CONSUMER_KEY` from the
environment, which the meshStack integration sets. The API endpoint is the `endpoint` input. It
takes the same credential as the OVHcloud Project building block, see its README. Besides
`/cloud/project/*`, which that README already lists, the bucket and its object listing use the v2
API, so the consumer key also needs `GET`, `POST`, `PUT` and `DELETE` on:

- `/v2/publicCloud/project/*`

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
