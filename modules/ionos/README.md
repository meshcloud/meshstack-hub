---
name: IONOS Cloud
description: meshStack integration with IONOS automates resource provisioning and governance, enabling secure and compliant cloud usage for your organization.
category: european
benefits:
  - Resource Provisioning
  - Group Membership Assignment
---

## Why users are created, not federated

The building blocks create an IONOS Cloud user for every meshStack user who gets access, and never
delete one. IONOS Cloud identity forces both, as of November 2026.

### IAM Federation does not replace user creation

IONOS Cloud has supported [IAM Federation](https://docs.ionos.com/cloud/set-up-ionos-cloud/management/identity-access-management/iam-federation/overview)
with SAML 2.0 and OIDC since July 2025. It only covers authentication:

- **User accounts must exist beforehand.** Nothing creates a user on first login, so something still
  has to create every user.
- **No group or access mapping.** IdP group claims don't map to IONOS Cloud groups. IONOS announces
  this "in future iterations". Group membership is still managed through the API.
- **Every user links their account by hand.** A user signs in to the DCD with their IONOS Cloud
  email and password and selects *Management > IAM Federation > Link*. No admin and no API can do
  that for them: the [federation API](https://docs.ionos.com/cloud/set-up-ionos-cloud/management/identity-access-management/iam-federation/api-how-tos)
  only reads links. A user therefore needs an IONOS Cloud password before they can use SSO.
- **SSO can't be enforced.** A user can unlink at any time.
- **No Terraform support.** The `ionoscloud` provider has no resource for identity providers or
  domains.

Federation thus adds a step for every user and saves none. The one-time domain verification (a DNS
TXT record per email domain) is not the problem. These modules don't set up federation. Revisit
this once IONOS ships access mapping.

### Deleting a user keeps their email reserved

[Deleting a user](https://docs.ionos.com/cloud/tools-cli/subcommands/user-management/delete) only
disables it. Its email address stays reserved, and creating a user with that email again fails
until IONOS support purges it.

The building blocks therefore create only missing users and never delete one. A user who loses
access is removed from the groups that grant it, and is found and reused when they get access
again.

### One user per person across all contracts

A username (the email) is unique across all IONOS Cloud contracts, even those of one reseller, and
a user belongs to exactly one contract. A member who already has a user in another contract can't
get one in the platform's contract, and the building block fails for them until IONOS support moves
or purges that user. Run the platform in the contract where your users already are.
