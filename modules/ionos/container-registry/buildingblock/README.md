---
name: IONOS Cloud Container Registry
supportedPlatforms:
  - ionos
description: Provisions an IONOS Cloud container registry with a token that can push and pull images.
# The credentials of an IONOS Cloud user arrive as static inputs. The ionos-landingzone reference
# architecture creates that user, one for all its service building blocks (its README says why), so
# this module has no backplane of its own.
requiresBackplane: false
---

# IONOS Cloud Container Registry Building Block

Creates a managed IONOS Cloud container registry and one registry token, `meshstack`, that may push
and pull every repository in it.

## The registry belongs to the contract

A registry is a contract-wide resource, not part of a virtual datacenter, so the building block
takes no datacenter id although it is ordered on the tenant. Deleting the tenant's datacenter
leaves the registry alone; deleting the building block deletes it, together with its images.

## Name and location

The registry name is the first label of its host name, `<name>.cr.de-fra.ionos.com`, so it is unique
across all IONOS Cloud contracts. The input takes the API's pattern,
`^[a-z][-a-z0-9]{1,61}[a-z0-9]$`. The building block appends no suffix, so a run fails when the name
is taken; `HEAD https://api.ionos.com/containerregistries/names/<name>` answers `200` for a taken
name and `404` for a free one.

`de/fra` is the only location the container registry offers, as `GET
https://api.ionos.com/containerregistries/locations` reports.

## The token

The token never expires. Its password is a building block output, because no IONOS Cloud secrets
manager building block exists yet to hand it over through, and meshStack shows it to everyone with
access to the building block. To rotate it, delete the token in the Data Center Designer, or with
`DELETE https://api.ionos.com/containerregistries/registries/<id>/tokens/<token id>`, and run the
building block again: it creates a new one.

## Vulnerability scanning

IONOS Cloud charges for vulnerability scanning, so it is off by default. The input can switch it on
for an existing registry.

## Authentication

The provider signs in with `IONOS_USERNAME` and `IONOS_PASSWORD` of a user with the privilege to
manage container registries, for example a contract administrator. The privilege is contract-wide:
the user sees every registry in the contract.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
