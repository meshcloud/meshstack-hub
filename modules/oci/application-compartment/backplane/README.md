# OCI Application Compartment – Backplane

This module sets up what the OCI Application Compartment building block needs in an OCI tenancy:

- **An IAM user with an API key**, which the building block signs in as. It can use API keys and
  nothing else, so it never signs in to the console.
- **A group with a policy at the tenancy root.** The group may manage compartments and policies in
  each parent compartment, manage groups in the tenancy, since IAM groups only exist at its root,
  and use users, which adding a project member to a group needs.

## Why a static credential

The OCI provider can exchange a workload identity token only through an OAuth client of the
identity domain, which the building block runner does not provide. So the building block needs an
API key. The private key lands in this module's state and reaches meshStack as a sensitive static
input of the definition.

## Prerequisites

Apply it with an OCI identity that may create users, groups and policies in the tenancy, such as a
member of the `Administrators` group. Tenancies with identity domains require an email for every
user: pass `email`.

## Usage

```hcl
module "backplane" {
  source = "github.com/meshcloud/meshstack-hub//modules/oci/application-compartment/backplane?ref=main"

  tenancy_ocid           = "ocid1.tenancy.oc1..example"
  name                   = "mesh-oci-compartment"
  parent_compartment_ids = ["ocid1.compartment.oc1..example"]
}
```

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
