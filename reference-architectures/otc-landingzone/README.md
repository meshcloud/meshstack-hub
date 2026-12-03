---
name: T Cloud Public Landing Zone
description: >
  Bootstraps a self-service-ready T Cloud Public (Open Telekom Cloud) platform: a backplane IAM user,
  an optional federated company identity provider, and the T Cloud Public Project platform with a
  default landing zone, and a management project of its own. Every project gets one IAM group per
  meshStack role, and federated users are mapped into those groups by the meshStack project they
  belong to.
cloudProviders:
  - otc
buildingBlocks:
  - path: otc/project
    role: Provisions a T Cloud Public project with one IAM group per meshStack role and records which federated users belong in them.
  - path: otc/federation-mapping
    role: Rebuilds the federated identity provider's mapping from every project's recorded members, from a function in the management project.
  - path: otc/network
    role: Optional service. Gives an application project a VPC, a subnet and an SNAT gateway for outbound traffic.
  - path: otc/obs-bucket
    role: Optional service. Gives an application project a KMS-encrypted OBS bucket with its own scoped access user.
  - path: otc/rds
    role: Optional service. Gives an application project a managed MySQL, PostgreSQL or SQL Server database in its network.
  - path: otc/cce
    role: Optional service. Gives an application project a CCE Kubernetes cluster in its network.
---

# T Cloud Public Landing Zone

## Overview

The **T Cloud Public Landing Zone** reference architecture turns a T Cloud Public domain into a
self-service-ready meshStack platform in one step. Application teams create meshStack projects in
its landing zone, and each one becomes a T Cloud Public project `<region>_<project>`, with access
that follows the meshStack project's roles.

Access runs through the company identity provider. T Cloud Public federates it into the domain, and
users sign in as virtual users. meshStack does not create IAM users. Instead, every project
building block writes mapping rules that put a project's users, matched by email, into that
project's IAM groups at sign-in.

**Target audience:**

- **Platform engineers** onboarding a T Cloud Public domain into meshStack who want application
  teams to get projects self-service, with access governed in meshStack and authenticated by the
  company identity provider.
- **Application teams** who need a T Cloud Public project and want to manage who can use it by
  managing their meshStack project.

## Architecture Diagram

The left half shows the company identity provider and the **T Cloud Public domain**: the backplane
IAM user, the identity provider federated into the domain, and the tenant projects under the region
project, each with its IAM groups. The right half is **meshStack**: the platform, its landing zone
and the project building block definition. Dotted edges across the boundary show how each meshStack
construct acts on T Cloud Public. Green nodes are created once per meshStack project; the management tenant is one of them.

![T Cloud Public Landing Zone reference architecture](otc-landingzone.svg)

## How It Works

Running this reference architecture:

1. Creates a **meshStack location**, unless the global location is chosen.
2. Sources the [`modules/otc`](../../modules/otc) platform integration, which:
   - creates the **backplane IAM user** `mesh-<platform identifier>` with an access key, in a group
     holding Security Administrator on the domain and Tenant Administrator on all projects. The
     building blocks this architecture registers authenticate as it;
   - with an identity provider, federates the **company identity provider** (SAML or OIDC) and
     creates the **mapping bucket** projects record their members in;
   - creates the meshStack **platform type** `OTC-<PLATFORM IDENTIFIER>`, one per landing zone so
     that several can share a meshStack instance;
   - registers the **T Cloud Public Project** platform, its default landing zone and the
     [`otc/project`](../../modules/otc/project) building block definition as the landing zone's
     mandatory building block.
3. Creates the **management project**: a meshProject `<platform identifier>-mgmt` in the workspace,
   with the workspace's owners and managers as Project Admins, and a tenant on the new platform. The
   project building block provisions it like any other project, as `<region>_<platform identifier>-mgmt`.
4. With an identity provider, registers the
   [`otc/federation-mapping`](../../modules/otc/federation-mapping) building block definition and
   orders it once on the management project.

For every meshStack project in the landing zone, the `otc/project` building block then:

1. Creates the project `<region>_<project>` under the region's project.
2. Creates one IAM group per meshStack role and gives it the T Cloud Public system roles that the
   **role mapping** names, on that project.
3. Fills the groups with the project's members: without an identity provider by adding their
   existing IAM users, with one by recording which emails belong in which group as
   `mappings/<region>_<project>.json` in the mapping bucket. See
   [Identity: two modes](#identity-two-modes).

### Identity: two modes

meshStack decides who is on which project in both modes. They differ in who the user is in T Cloud
Public, and that decides what puts them into the project groups.

| | Without an identity provider | With an identity provider |
|---|---|---|
| Who signs in | a local IAM user, with a T Cloud Public password | a federated *virtual user*, with the company account |
| Who creates the user | the platform team, in the IAM console | nobody; it exists for the session only |
| What fills the project groups | the project building block, with Terraform | the identity provider's mapping, at sign-in |
| Federation mapping function | not deployed | deployed in the management project |
| A role change in meshStack applies | on the project building block's next run | at the user's next sign-in |

#### Without an identity provider

The project building block puts each member's existing IAM user into the group of their role. IAM
usernames cannot contain an `@`, and the provider looks users up by name only, so a member's IAM user
is the one named like the part of their email before the `@`: `jane.doe@example.com` is `jane.doe`.
meshStack creates no users. A project run fails, naming the user, while one of its members has no
IAM user yet.

#### With an identity provider

A virtual user does not exist in IAM, so there is nobody to put into a group. Their groups come only
from the identity provider's mapping rules, evaluated at sign-in. A provider has a single mapping
that every project contributes to, so no project writes it. Each project only writes its own record
in the bucket, which no other project touches. The federation mapping building block runs a
FunctionGraph function in the management project that rebuilds the whole mapping from all records:

- whenever a record is written or deleted (an OBS trigger on `mappings/*.json`),
- and every hour regardless, which repairs a dropped event.

The function runs one instance at a time, so two rebuilds never interleave. A role change in
meshStack applies from the user's next sign-in after the rebuild, usually seconds later.

#### Why virtual users, not IAM user SSO

T Cloud Public can also link a federated sign-in to an existing IAM user (*IAM user SSO*). Users
would then be real IAM users again, and the Terraform of the mode without an identity provider would
fill the groups with no function at all. But every user would have to be created in IAM and linked
to their identity in the identity provider first, and T Cloud Public offers no SCIM to automate
that. Connecting an identity provider is meant to end user maintenance in T Cloud Public, so this
landing zone uses virtual users and accepts the function as the price. IAM user SSO fits only an
organisation that already provisions IAM users through a process of its own.

### Authentication

T Cloud Public's Terraform provider cannot exchange an OIDC token for credentials, so meshStack's
workload identity federation is not usable yet:

- This building block runs with an **access key and secret key** you supply, of an IAM user in the
  domain's `admin` group. They are used on every run.
- The project and federation mapping building blocks run as the **backplane IAM user**, whose access
  key reaches meshStack as sensitive static inputs.
- The function holds no key at all: it acts as an agency delegated to FunctionGraph.

## Getting Started

### Prerequisites

| Requirement | Description |
|---|---|
| T Cloud Public domain | With an IAM user in the domain's `admin` group, and an access key for it. Use the account name exactly as the console shows it, e.g. `OTC-EU-DE-00000000001000000000`. |
| Identity provider *(recommended)* | SAML metadata URL, or the OIDC issuer and client ID. The email claim or attribute must carry exactly the address meshStack knows for each user. For OIDC, register the IdP's redirect URI shown in the T Cloud Public console. |

### Deployment Order

Order the **T Cloud Public Landing Zone** building block once per workspace. In the same run it
creates the platform, the landing zone and the project building block definition, then the
management project through that landing zone, then the federation mapping building block on it.
Application teams can then create meshStack projects in the landing zone.

### Playground Mode

`playground_mode` defaults to `true`, so an unconfigured deployment is a throwaway one. The platform
identifier and the backplane IAM user name get a random suffix, because a platform identifier is
unique across the whole meshStack instance, and an IAM user name is unique across the domain.

**A playground platform is for the deploying workspace only.** Do not publish it or its project
building block definition to other workspaces. Set `playground_mode = false` for a platform that is
actually used. The flag reaches the building block as a `STATIC` input, so whoever orders the
architecture cannot change it.

### Several Landing Zones in One Domain

T Cloud Public has no folders: every project sits directly under its region, named
`<region>_<meshProject identifier>`. When two meshStack instances run a landing zone in the same
domain, two meshProjects with the same identifier would claim the same project. Set
`project_name_prefix` on one of them, for example `meshstack-dev-`, so that its projects are named
`eu-de_meshstack-dev-<identifier>` and show where they come from. Its groups follow, since they are
named after the project. The prefix and the identifier share the 48 characters a project name may
have after the region.

The `cce_admin_trust` agency exists once per domain, so set `create_cce_admin_trust = false` on
every landing zone but the first. Everything else the architecture creates in the domain carries its
platform identifier.

### Approval Gates

`approval_policies` sets which run triggers need an operator's approval before a run of this
architecture is applied. It defaults to no gate at all.

### Service Building Blocks

The **Services** input picks which service building block definitions the landing zone offers to
application teams. Each one is a hub module of its own that wraps a T Cloud Public partner Terraform
module, pinned to a release, and runs in the application team's project:

| Service | Hub module | Wraps |
|---|---|---|
| Network | [`otc/network`](../../modules/otc/network) | iits-consulting VPC and SNAT modules |
| OBS Bucket | [`otc/obs-bucket`](../../modules/otc/obs-bucket) | iits-consulting restricted OBS module |
| RDS | [`otc/rds`](../../modules/otc/rds) | iits-consulting RDS module |
| CCE | [`otc/cce`](../../modules/otc/cce) | iits-consulting CCE module |

No service holds an access key. Each signs in through workload identity federation: this
architecture federates meshStack's run identity as one identity provider per service definition,
whose rule admits only that definition's runs into an IAM group with that service's permissions.
A pre-run script exchanges the run token for a temporary access key. See
[`otc/workload-identity`](../../modules/otc/workload-identity).

RDS and CCE run inside a **Network** building block as its children, so they need the Network
service too, and an application team orders it first. Removing a
service from the selection deletes its building block definition, which meshStack refuses while
building blocks of it still exist.

## Not Yet Covered

- **Hub-and-spoke networking.** T Cloud Public documents a hub VPC with a NAT gateway and spoke
  VPCs peered to it. A hub building block and a self-service spoke VPC building block would add it.
  T Cloud Public has no built-in IP address management, so the address plan would need its own
  allocation.
- **Security baseline.** A Cloud Trace Service tracker writing to a KMS-encrypted OBS bucket, and the
  domain's password, login and protection policies.
- **Project starterkit** that creates a meshStack project and its T Cloud Public project in one order.

## Shared Responsibilities

| Responsibility | Platform Team | Application Team |
|---|:---:|:---:|
| Provide the admin access key, domain and role mapping | ✅ | ❌ |
| Run the management project and the federation mapping function in it | ✅ | ❌ |
| Federate the company identity provider, and re-run the building block after it rotates its signing keys | ✅ | ❌ |
| Provision the T Cloud Public Project platform and default landing zone | ✅ | ❌ |
| Request T Cloud Public projects through the landing zone | ❌ | ✅ |
| Choose which service building blocks the landing zone offers | ✅ | ❌ |
| Order and run service building blocks in their projects | ❌ | ✅ |
| Decide who is on each project, and with which role | ❌ | ✅ |
| Build and run workloads inside the projects | ❌ | ✅ |
