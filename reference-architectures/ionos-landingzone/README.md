---
name: IONOS Cloud Landing Zone
description: >
  Turns an IONOS Cloud contract into a meshStack platform with one contract administrator as the
  only prerequisite: the IONOS Cloud Datacenter platform and its landing zone, which gives every
  meshStack project a virtual datacenter, one group per project role and IONOS Cloud users for its
  members.
cloudProviders:
  - ionos
buildingBlocks:
  - path: ionos/datacenter
    role: Creates a project's virtual datacenter, one group per meshStack role with a share on it, and the IONOS Cloud users of the project's members.
---

# IONOS Cloud Landing Zone

## Overview

This reference architecture turns an IONOS Cloud contract into a meshStack platform in one run.
Application teams create meshStack projects in its landing zone, and each one becomes a virtual
datacenter named `<prefix>-<workspace>-<project>`, with access that follows the meshStack project's
roles.

The only prerequisite is a contract administrator. IONOS Cloud has no workload identity federation
and no API to link users to an identity provider, so the building blocks sign in as this
administrator and create an IONOS Cloud user for every project member who has none yet. The
[IONOS Cloud platform readme](../../modules/ionos/README.md) explains why users are created rather
than federated.

**Target audience:**

- **Platform engineers** onboarding an IONOS Cloud contract into meshStack who want application
  teams to get datacenters self-service, with access governed in meshStack.
- **Application teams** who need an IONOS Cloud datacenter and want to manage who can use it by
  managing their meshStack project.

## Architecture Diagram

The top is **meshStack**: the platform, its landing zone and the datacenter building block
definition. Below is the **IONOS Cloud contract**: the administrator the building blocks sign in
as, and per meshStack project a datacenter, its groups and the users of its members. Dotted
edges show what each meshStack construct creates in IONOS Cloud; green nodes exist once per
meshStack project.

![IONOS Cloud Landing Zone reference architecture](ionos-landingzone.svg)

## How It Works

Running this reference architecture:

1. Checks that the administrator can sign in and list the contract's users.
2. Creates a **meshStack location**, unless the global location is chosen.
3. Sources the [`ionos/datacenter`](../../modules/ionos/datacenter) integration, which creates the
   meshStack **platform type**, `IONOS` by default, and registers the **IONOS Cloud Datacenter**
   platform, its default landing zone and the datacenter building block definition as the landing
   zone's mandatory building block. A platform type name is unique across the meshStack instance,
   so a second IONOS Cloud landing zone in the same instance names another one, or reuses the type
   with **Create Platform Type** off. That also adopts a type that exists from before, since
   meshPanel cannot delete one.
4. Registers the service building block definitions picked under **Services**, all by default.
   Teams add them to a project's datacenter tenant:

   | Service | Module | What a team gets |
   |---|---|---|
   | Server | [`ionos/server`](../../modules/ionos/server) | a VM with a public IP, SSH from a chosen CIDR, a generated key |
   | Storage Bucket | [`ionos/storage-bucket`](../../modules/ionos/storage-bucket) | an Object Storage bucket the project's members reach with their own S3 keys |
   | PostgreSQL | [`ionos/postgresql`](../../modules/ionos/postgresql) | a DBaaS cluster on a private LAN of the datacenter |
   | Kubernetes | [`ionos/kubernetes`](../../modules/ionos/kubernetes) | a managed cluster with a node pool in the datacenter |
   | Container Registry | [`ionos/container-registry`](../../modules/ionos/container-registry) | a private registry with a push/pull token |

   Deselecting a service deletes its definition.

For every meshStack project in the landing zone, the datacenter building block then:

1. Creates an IONOS Cloud user for every project member who has none yet, in its pre-run script.
   It never deletes one, because IONOS Cloud keeps a deleted user's email reserved.
2. Creates the virtual datacenter `<prefix>-<workspace>-<project>` in the chosen location.
3. Creates one group per meshStack role (`admin`, `user`, `reader`) with the role's members, and
   shares the datacenter with each group.

### One contract, several meshStacks

An IONOS Cloud username is unique across all contracts, so a person can have a user in one contract
only. Several meshStack instances, such as a demo and a production one, therefore share one
contract rather than each getting its own. Each orders this architecture with its own
**Datacenter Name Prefix**, and every datacenter's name shows which meshStack it belongs to.

### Credentials

The administrator's username and password are inputs of this building block, the password a
sensitive one. A password does not expire, unlike an IONOS Cloud API token. When it changes, update
the **Password** input and run this building block again. Two-factor authentication must be off for
the administrator, or the API rejects the password.

Only two building block definitions store the administrator's password, as a sensitive static
input, and sign in with it on every run:

| Building block | Needs the administrator because |
|---|---|
| Datacenter | it creates IONOS Cloud users and groups, which only an administrator may |
| Storage Bucket | only an administrator's S3 key can create a bucket the contract owns; the definition stores one such key |

> [!WARNING]
> A contract administrator can change and delete anything in the contract, including what other
> meshStack instances or teams run there. Treat access to the workspace that owns these
> definitions like access to the contract.

Server, PostgreSQL, Kubernetes and Container Registry sign in as a **service user** instead, which
this building block creates when you select any of them: `<administrator>+meshstack-<platform>-<random>@<domain>`,
no administrator, in the group `meshstack-<platform>-services` with only the privileges the selected
services need (internet access, DBaaS, Kubernetes clusters, container registries). The datacenter
building block shares every datacenter with that group, so the service user reaches only the
datacenters of this landing zone, plus the clusters it created itself. Two limits remain:

- The container registry privilege is contract-wide: the service user can see and manage every
  registry in the contract, not only its own.
- A datacenter created before the service user existed gets the group's share on its next run.

#### Why one service user instead of a backplane per building block

Only an administrator can create IONOS Cloud users and groups, and a datacenter can only be shared
with a group. A backplane per building block would therefore still need the administrator, and would
add a user, a group and a share on every datacenter for each building block, without granting any
less: the service user's group already holds only the privileges of the selected services.

## Getting Started

### Prerequisites

| Requirement | Description |
|---|---|
| IONOS Cloud contract | A contract administrator with two-factor authentication off. Its username and password are the only credentials this architecture needs. |

### Deployment Order

Order the **IONOS Cloud Landing Zone** building block once per platform. Application teams can then
create meshStack projects in the landing zone.

## Shared Responsibilities

| Responsibility | Platform Team | Application Team |
|---|:---:|:---:|
| Provide the contract administrator and keep its password current | ✅ | ❌ |
| Provide the IONOS Cloud Datacenter platform and its landing zone | ✅ | ❌ |
| Publish the platform and definition for other workspaces | ✅ | ❌ |
| Create meshStack projects in the landing zone | ❌ | ✅ |
| Decide who is on each project, and with which role | ❌ | ✅ |
| Set their IONOS Cloud password through "Forgot password" at the DCD login | ❌ | ✅ |
| Manage servers, networks and storage inside the datacenter | ❌ | ✅ |
