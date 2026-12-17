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
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12.0 |
| <a name="requirement_ionoscloud"></a> [ionoscloud](#requirement\_ionoscloud) | >= 6.7.0, < 7 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ionoscloud_container_registry.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/container_registry) | resource |
| [ionoscloud_container_registry_token.this](https://registry.terraform.io/providers/ionos-cloud/ionoscloud/latest/docs/resources/container_registry_token) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_location"></a> [location](#input\_location) | IONOS Cloud location of the registry. `de/fra` is the only one the container registry offers. | `string` | n/a | yes |
| <a name="input_registry_name"></a> [registry\_name](#input\_registry\_name) | Name of the registry, which is also the first label of its host name and therefore unique across IONOS Cloud. | `string` | n/a | yes |
| <a name="input_vulnerability_scanning"></a> [vulnerability\_scanning](#input\_vulnerability\_scanning) | Scan pushed images for vulnerabilities, which IONOS Cloud charges extra for. | `bool` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_docker_login"></a> [docker\_login](#output\_docker\_login) | Command that signs Docker in to the registry, reading the token password from stdin. |
| <a name="output_registry_host"></a> [registry\_host](#output\_registry\_host) | Host images are pushed to and pulled from, and `docker login` targets. |
| <a name="output_registry_name"></a> [registry\_name](#output\_registry\_name) | Name of the registry. |
| <a name="output_summary"></a> [summary](#output\_summary) | Markdown summary shown in meshPanel after the run. |
| <a name="output_token_password"></a> [token\_password](#output\_token\_password) | Password of `token_username`. |
| <a name="output_token_username"></a> [token\_username](#output\_token\_username) | Username of the registry token that may push and pull every repository. |
<!-- END_TF_DOCS -->
