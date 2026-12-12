---
name: STACKIT Landing Zone Accelerator
supportedPlatforms:
  - stackit
description: Applies the STACKIT Landing Zone Accelerator with a STACKIT Landing Zone Configurator export, and registers a STACKIT platform with one landing zone and one environment definition per landing zone of the export.
---

This building block decodes the pasted Configurator export with
`provider::terraform::decode_tfvars` and passes its values to the accelerator's `src/` at
`accelerator_ref`, any git ref of the accelerator, with `landing_zones = {}` and `sandboxes = []`:
the export's entries are example projects. The export's `Accelerator source` header names
the commit the export was made for; another ref works when the export's variables fit that version.
An input the export leaves out keeps the accelerator's default. The block creates one root folder,
`<platform identifier>` or `playground-<platform identifier>`, in the export's `rm_folder_parent_id`
or the organization, and passes it to the accelerator as `rm_folder_parent_id`. In playground mode
it appends the platform identifier's random suffix to the connectivity naming patterns, which name
the network areas and the hub project. The export may
only set the inputs `main.tf` passes on; firewall credentials and `bucket_naming` are rejected.

It then sources [`modules/stackit`](../../../modules/stackit) with `stackit_landing_zones`: one
landing zone per entry of the export's `landing_zones`, keyed by the entry key lowercased with each
run of other characters than letters and digits turned into a dash. Its folder is the accelerator's
corporate folder when the entry's `corporate` is true or unset, and the public folder otherwise.
When the export's `rm_folders` has `sandboxes`, a `sandbox` landing zone uses that folder. The
STACKIT Project definition creates a tenant's project in the folder of its landing zone. Its service
account lives in the accelerator's management project.

[`environments.tf`](environments.tf) registers one definition per landing zone, implemented by
[`../environment`](../environment): a project with the tags of `tags.project` and the
orderer's display name in the tag `tags.project_owner_tag_key`, a tenant, the STACKIT Project
building block, and a purge of its own building block at the end.

Every STACKIT provider of the run, the accelerator's own included, authenticates with the
`STACKIT_SERVICE_ACCOUNT_KEY` environment variable. meshStack sets it from the input of that name.

The user-facing readme is maintained inline in the `readme` field of the
`meshstack_building_block_definition` in
[`../meshstack_integration.tf`](../meshstack_integration.tf).

Its variables are declared in [`variables.tf`](variables.tf).
