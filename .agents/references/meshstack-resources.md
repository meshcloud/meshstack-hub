---
description: Conventions for meshStack provider resources in meshstack-hub — point every *_ref attribute at the target's ref output, ignore changes to meshstack_platform availability, and assert the run status of every child meshstack_building_block a starterkit or composition orders.
---

# meshStack Provider Resources

These rules hold wherever meshStack resources are declared: `meshstack_integration.tf`, a
starterkit's `buildingblock/`, or a `reference-architectures/` module.

<!-- scorecard-checks: meshstack_ref_output -->
## Referencing meshStack Objects

Point every `*_ref` attribute at the target resource's `ref` output. Never build the object by hand:

```hcl
resource "meshstack_landingzone" "this" {
  spec = {
    platform_ref = meshstack_platform.this.ref # not { uuid = ...metadata.uuid }
  }
}

resource "meshstack_building_block_definition" "this" {
  spec = {
    supported_platforms = [meshstack_landingzone.this.ref]
  }
}
```

`ref` carries the `kind` next to the identifier, in exactly the shape the pointing attribute
expects. A hand-built object usually omits the `kind`, so a reference to the wrong kind of object is
caught only when meshStack rejects the apply.

Twelve resources expose `ref`: `meshstack_building_block`, `meshstack_building_block_definition`,
`meshstack_building_block_runner`, `meshstack_integration`, `meshstack_landingzone`,
`meshstack_location`, `meshstack_payment_method`, `meshstack_platform`, `meshstack_platform_type`,
`meshstack_project` (provider v0.29.0), `meshstack_tenant` and `meshstack_workspace`. An object this
configuration does not manage arrives as a ref-typed variable whenever its ref holds a `uuid`,
because nobody types a uuid. A ref by name may be built from a variable or a literal anywhere, such
as a location or workspace name, because a building block input from meshStack is a plain string.
For the same reason a building block may build `{ kind = "meshTenant", uuid = var.tenant_uuid }` for
its own tenant, which only reaches it as a `MESHSTACK_TENANT_UUID` input. A project binding's
`target_ref` takes the project's `ref`; the other binding refs, `role_ref` and a workspace binding's
`target_ref`, keep their literals, which take an identifier with no `kind`. A project takes its
payment method as `payment_method_ref`, never as the deprecated `payment_method_identifier`. A
building block is ordered against a definition *version*, which `ref` does not identify — that one
takes `version_latest` or `version_latest_release`.

<!-- scorecard-checks: platform_lifecycle_ignore_availability -->
## `meshstack_platform` Lifecycle

Every `meshstack_platform` resource must include a `lifecycle` block that ignores changes to `availability`:

```hcl
resource "meshstack_platform" "this" {
  # ...
  lifecycle {
    ignore_changes = [spec.availability]
  }
}
```

The `availability` field controls publication state and access restrictions. meshStack operators modify this after initial deployment (e.g. to publish a platform to users) — Terraform must not reset it on subsequent applies.

## Secrets

Never write a `{ secret_value = ... }` object by hand. `secret_value` is write-only: it is null in
every plan and in state, so without a `secret_version` the provider has nothing that says the value
changed. It then sends the secret once on create and never again — a rotated credential stays
stale, and an input added to an existing resource arrives empty, which pauses a building block run
in `PROVIDE_INPUT`.

Always write both fields, keying the version to the value's hash:

```hcl
access_token = {
  secret_value   = var.replicator_token
  secret_version = nonsensitive(sha256(var.replicator_token))
}
```

Wrap the hash in `nonsensitive(...)` when the value is sensitive, so `secret_version` stays readable
in the plan — that hash is the visible rotation trigger. Leave the wrap off when the value is not
sensitive.

Do not use `provider::meshstack::non_ephemeral_secret` yet, even though its documentation offers it
as the one-call form of exactly this. Terraform skips a provider-defined function whose argument is
unknown and takes the whole result as unknown, and it cannot descend into an unknown object to null
the write-only `secret_value`. A secret that another resource in the same apply produces is unknown
while planning, so the plan fails with *"returned a value for the write-only attribute … during
planning"*. Written out by hand the object itself is known and only its attributes are unknown,
which plans fine. The fix is in the provider; switch over once a release carries it.

Prefer storing no secret at all: use workload identity federation where meshStack supports it, or
feed `secret_value` from an `ephemeral` resource.

<!-- scorecard-checks: no_sensitive_outputs -->
## No Credentials in Outputs

A credential a building block creates goes to a secret store of the platform, such as the STACKIT
Secrets Manager or Azure Key Vault, and the building block outputs where it is. Access then follows
the store's permissions, and a consumer reads the current value when it runs. So no output of a
`buildingblock/` root sets `sensitive = true`, and no BBD output is declared sensitive.

<!-- scorecard-checks: sensitive_inputs_ephemeral -->
## Ephemeral Sensitive Inputs

The runner uploads the plan file of every run to meshStack, which keeps it. A variable with only
`sensitive = true` sits in that plan in plain text; `ephemeral = true` keeps it out, and the apply
still gets the value. So every sensitive variable of a `buildingblock/` root is also ephemeral.
OpenTofu accepts an ephemeral value only in provider blocks, write-only arguments (`*_wo`),
ephemeral resources, ephemeral locals and outputs, and conditions; a variable used anywhere else
needs a rework first, such as writing it to its target through a `*_wo` argument.

<!-- scorecard-checks: child_bb_run_postcondition -->
## Ordering Child Building Blocks

A starterkit or composition orders `meshstack_building_block` resources on behalf of a tenant.
Every one of those resources must assert that its run succeeded:

```hcl
resource "meshstack_building_block" "example" {
  # ...
  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}
```

Copy those four lines verbatim, in every child building block, including the ones in
`reference-architectures/` — the scorecard does not check this rule there.
Do not write a per-block message: OpenTofu prints the resource address and the file and line of the
failing postcondition, and `self` supplies the uuid, health status and action, so the identical
message names the specific block anyway. `status.succeeded` needs meshStack provider v0.27.0, so a
module with this postcondition requires `>= 0.27.0`.

**Why the check has to be in the configuration.** From meshStack provider v0.25.2 on, a run that
does not succeed never fails the apply — the provider warns, keeps the block, and the next plan
runs it again ([provider #277](https://github.com/meshcloud/terraform-provider-meshstack/issues/277)).
That is right for the building block itself — OpenTofu and Terraform taint a resource whose
creation errors and always replace a tainted resource, so the old behaviour destroyed a building
block that a single re-run would have repaired. It is wrong for a starterkit, whose own run would
succeed while the tenant is missing what it ordered.

The provider cannot supply the check for you. The plugin protocol has no way to declare a lifecycle
condition — `precondition` and `postcondition` are core configuration constructs — and even if it
had one, the only way a provider can fail an apply is an error diagnostic from `Create`, which is
the tainting that keeping the block was about. A postcondition is evaluated after the resource is
written to state and after every taint call site, so it fails the parent run and still leaves the
child block in state for the next apply to repair.

**Keep `wait_for_completion` at its default `true`.** With `false` the create returns while the run
is still running, and the postcondition then fails on a run that had not finished.

**What a run that did not succeed does on the next plan** depends on whether the provider plans a
re-run. The provider reads the run through `status.action`; the
[meshStack docs](https://docs.meshcloud.io/concepts/building-block/#waiting-for-a-run) explain how.

- `REVIEW_ERRORS` or `REVIEW_ABORTED_RUN` — the provider plans an in-place re-run, which makes
  `succeeded` unknown in the plan, so the postcondition moves to the apply. If the re-run does not
  succeed either, the postcondition is what fails that apply: the provider itself only ever warns
  about a run status. A run that meshStack could not start also reads as `REVIEW_ERRORS` and is
  repaired the same way.
- `PROVIDE_INPUT`, `WAITING_FOR_DEPENDENCY` or `APPROVE_RUN` — the provider plans no re-run,
  `succeeded` stays known, and the postcondition **fails the plan**, not just the apply. That is the
  intended signal: no apply will fix this by itself, so someone has to supply the input or approve
  the run in meshPanel. A child block that is *meant* to park — one whose definition requires an
  approval — is one case for a looser condition, e.g.
  `self.status.succeeded || self.status.action == "APPROVE_RUN"`. The other is a child that needs
  the Platform Tenant ID its parent's run sets, such as a network ordered by the block that
  allocates the project:
  `self.status.succeeded || self.status.action == "WAITING_FOR_DEPENDENCY"`, plus `PENDING` and
  `IN_PROGRESS` when a refresh may catch the child's first run still going.


## A Tenant Whose Resource Comes From a Building Block

A meshTenant can stand for any resource a platform hands out: a STACKIT project, a Kubernetes
namespace, a database on a shared server. When a building block ordered on the tenant allocates
that resource, the tenant only takes over its identifier: the block's `PLATFORM_TENANT_ID` output
becomes the tenant's `spec.platform_tenant_id`, for example a STACKIT project uuid.

- Create such a tenant with `wait_for_completion = false`. It gets its id only after the block on
  it has run, and the block can only be ordered once the tenant exists.
- Set `wait_for_deletion = true`, so destroy waits until meshStack has deleted the tenant. The
  block references the tenant, so OpenTofu deletes the block first.
- Read the id from the tenant, as [Reading a Child's Outputs](#reading-a-childs-outputs) describes.

## Reading a Child's Outputs

A child's `status.outputs` are unknown for one plan whenever the child re-runs: its definition
changed (the `content_hash` of `version_latest`), or one of its inputs is unknown. Nothing derived
from them may force a replacement: an argument that requires replacement, a `for_each` key, a
`count`, a `lifecycle.enabled` or a provider configuration. Guard such a place in one of these ways:

- `ignore_changes` on that argument, when the value cannot change for the life of the resource
  (the Secrets Manager users and their `instance_id`);
- a value this configuration already knows: a variable, a constant, or a naming convention such as
  the Secrets Manager path prefix;
- a `terraform_data` pin with `ignore_changes = [input]`, read through its `output`. A pin added to
  an existing configuration is unknown on its first plan, like any resource being created, so it
  does not guard an upgrade;
- an attribute meshStack derives from the output: the tenant's `spec.platform_tenant_id` for a
  `PLATFORM_TENANT_ID` output, falling back to the output only while the tenant has none.

An output that only feeds another building block's input needs no guard: that block runs once more
with the same value.

A child whose run failed may have no outputs at all, and a bare `status.outputs["x"]` then fails
every plan of the parent, its destroy included. Where the parent must still tear down after a failed
child, read the output in `try()` with a fallback from this configuration, such as the naming
convention of a Vault path, and let the child's postcondition fail the apply. Most outputs need no
fallback: add one where a failed child would otherwise block the destroy.
