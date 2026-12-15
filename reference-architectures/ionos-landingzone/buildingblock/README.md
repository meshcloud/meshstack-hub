---
name: IONOS Cloud Landing Zone
supportedPlatforms:
  - ionos
description: Onboards an IONOS Cloud contract into meshStack (location, IONOS Cloud Datacenter platform with its default landing zone and the datacenter building block definition), signing in as a contract administrator.
---

This building block bootstraps the IONOS Cloud Datacenter platform inside a meshStack workspace. It
checks that the contract administrator can sign in, creates a meshStack location unless the global
one is used, and sources the [`modules/ionos/datacenter`](../../../modules/ionos/datacenter)
integration to register the platform, its default landing zone and the datacenter building block
definition.

You provide the administrator's username and password, the location datacenters are created in and
an optional datacenter name prefix as inputs. The password is a sensitive input, which the
datacenter building block definition stores to sign in with on every run.
