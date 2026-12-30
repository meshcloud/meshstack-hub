---
name: OCI Landing Zone
description: >
  Turns an Oracle Cloud Infrastructure tenancy into a meshStack platform in one run: a compartment
  layout with a Cloud-Native landing zone separated by environment and a Sandbox landing zone, and
  the OCI Compartment platform, which gives every meshStack project a compartment with one IAM
  group per project role.
cloudProviders:
  - oci
buildingBlocks:
  - path: oci/application-compartment
    role: Creates a project's compartment below its landing zone's compartment, one IAM group per meshStack role and a policy granting each group access.
---

# OCI Landing Zone

## Overview

This reference architecture turns an OCI tenancy into a meshStack platform in one run. It lays out
one compartment per landing zone below a root compartment you choose, registers the **OCI
Compartment** platform with a **Cloud-Native** and a **Sandbox** landing zone, and creates the
backplane the compartment building blocks sign in as.

Application teams then create meshStack projects in a landing zone, and each one becomes a
compartment named `<platform>-<workspace>-<project>`, with access that follows the meshStack
project's roles. In the Cloud-Native landing zone the project's environment tag decides which
environment compartment it lands in; in the Sandbox landing zone every project lands side by side.

**Target audience:**

- **Platform engineers** onboarding an OCI tenancy into meshStack who want application teams to get
  compartments self-service, with access governed in meshStack.
- **Application teams** who need an OCI compartment and want to manage who can use it by managing
  their meshStack project.

## Architecture Diagram

The top is **meshStack**: the platform, its two landing zones and the compartment building block
definition both of them run. Below is the **OCI tenancy**: the compartment layout this architecture
creates below the root compartment, the backplane user, and per project a compartment with its
three groups.

![OCI Landing Zone reference architecture](oci-landingzone.svg)

## How It Works

1. A platform engineer orders the building block once in a workspace, with the API key of a tenancy
   administrator. The run creates `<platform>-cloud-native` with one compartment per environment,
   and `<platform>-sandbox`, below the root compartment.
2. It sources the [`oci/application-compartment`](../../modules/oci/application-compartment)
   integration. That creates the backplane — an OCI user with an API key, in a group whose policy
   only manages compartments and policies below these compartments, and groups — and registers the
   platform type, the platform, both landing zones and the compartment building block definition
   as their mandatory building block. The definition receives the compartment of each landing zone
   and environment as a static input, so nobody copies OCIDs by hand.
3. For every meshStack project the compartment building block reads its tenant's landing zone and
   the project's environment tag, creates the compartment below the matching parent, and returns
   its OCID as the tenant's platform tenant ID.
4. It creates three IAM groups at the tenancy root, `-readers`, `-users` and `-admins`, with a
   policy on the compartment, and puts every project member into the group of their highest
   meshStack role.

### Credentials

The administrator API key is used by this run only. Every compartment building block signs in as
the backplane user, whose private key the run hands to the definition as a sensitive static input.
Workload identity federation would not remove the static secret: OCI exchanges an external token
only for an OAuth confidential app that authenticates with its client secret, unless the caller runs
on OCI compute. So the backplane keeps an API key.

### Users and single sign-on

The building block matches project members to OCI users by email and never creates users. Give
**Identity Provider** the SAML metadata URL of your company identity provider, such as an
enterprise application of Microsoft Entra ID that sends the email as NameID, and the run federates
it into the tenancy's default identity domain, with users created on first sign-in. Or leave it
empty and set up single sign-on yourself. A member who has never signed in to OCI is skipped and
joins their group on the next run.

The identity domain takes one identity provider per issuer, so remove one you set up by hand before
you give its metadata URL. To show the new identity provider on the OCI Console sign-in page, add it
to the identity provider rule of the OCI Console once: the rule belongs to the identity domain, not
to this run.

### Audit log

Set **Audit Log Retention** to make OCI keep the audit log for up to 365 days. It is a setting of
the whole tenancy, so leave it empty when another team owns it.

## Getting Started

### Prerequisites

| Requirement | Description |
|-------------|-------------|
| OCI tenancy | With an identity domain and single sign-on for the people who will use meshStack projects. |
| Administrator API key | Of an OCI user who may create compartments below the root compartment and users, groups and policies at the tenancy root, such as a member of `Administrators`. |
| Root compartment | An existing compartment the landing zone compartments go to, or the tenancy itself. |
| Environment tag | A meshStack project tag, `environment` unless you name another one, whose values match the Cloud-Native environments. |

### Deployment Order

1. Import the building block definition from [`meshstack_integration.tf`](meshstack_integration.tf)
   into the platform team's workspace.
2. Order it once, with the tenancy, the administrator API key, the root compartment and the email
   of the backplane user.
3. Publish the platform in meshPanel when it should be visible beyond the owning workspace.

## Shared Responsibilities

| Responsibility | Platform Team | Application Team |
|----------------|:---:|:---:|
| Provide the administrator API key and single sign-on | ✅ | ❌ |
| Provision the compartment layout and the OCI Compartment platform | ✅ | ❌ |
| Request compartments through the landing zones | ❌ | ✅ |
| Decide who is on each project, and with which role | ❌ | ✅ |
| Manage resources inside the compartment | ❌ | ✅ |
| Empty the compartment before deleting the project | ❌ | ✅ |
