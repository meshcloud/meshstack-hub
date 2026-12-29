---
name: OCI Landing Zone
supportedPlatforms:
  - oci
description: Onboards an OCI tenancy into meshStack (compartment layout, backplane, location, OCI Compartment platform with a Cloud-Native and a Sandbox landing zone, and the compartment building block definition), signing in as a tenancy administrator.
---

This building block bootstraps the OCI Compartment platform inside a meshStack workspace. It creates
the compartments of the Cloud-Native landing zone, one per environment, and of the Sandbox landing
zone below a root compartment, a meshStack location unless the global one is used, and sources the
[`modules/oci/application-compartment`](../../../modules/oci/application-compartment) integration to
create the backplane and register the platform, both landing zones and the compartment building
block definition.

You provide the tenancy, the API key of an administrator, the root compartment and the email of the
backplane user as inputs. The administrator's private key is a sensitive, ephemeral input that only
this run uses.
