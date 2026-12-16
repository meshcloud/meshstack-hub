---
description: Core OpenTofu coding conventions for meshstack-hub HCL — always develop and validate against OpenTofu (not Terraform), prefer the `lifecycle.enabled` meta-argument over `count = condition ? 1 : 0`, `snake_case` variable naming, provider version constraints that float inside one breaking-change line, a committed dependency lock file for every building block, commenting what every `try` swallows, and building block outputs that are never sensitive.
---

# Terraform / OpenTofu Conventions

## Always Use OpenTofu

meshstack-hub modules target **OpenTofu**, not HashiCorp Terraform. Use the `tofu` CLI locally
(`tofu validate`, `tofu test`, `tofu fmt`) instead of `terraform`. This isn't just a CLI swap —
conventions elsewhere in this repo depend on OpenTofu-specific features, e.g. `const = true` on
`variable "hub"` for static evaluation at `init` time ([meshstack-integration.md § Shared Variable Conventions](meshstack-integration.md#shared-variable-conventions))
and `lifecycle.enabled` below.

Which OpenTofu a module actually gets at run time is set by its building block definition's
`terraform_version` — see [meshstack-integration.md § Runtime version](meshstack-integration.md#runtime-version-terraform_version). Features used here must exist in the version
pinned there.

## Prefer `lifecycle.enabled` Over `count = condition ? 1 : 0`

OpenTofu >= 1.11.0 supports a `lifecycle { enabled = <bool> }` meta-argument that conditionally
creates or removes a single resource instance without going through a list-like `count` index.

Avoid:

```hcl
resource "aws_iam_openid_connect_provider" "backplane" {
  count = var.create_oidc_provider ? 1 : 0

  url            = var.workload_identity_federation.issuer
  client_id_list = [var.workload_identity_federation.audience]
}

# every reference needs a [0] index and a try() fallback against the data-source counterpart
locals {
  oidc_provider_arn = try(aws_iam_openid_connect_provider.backplane[0].arn, ...)
}
```

Prefer:

```hcl
resource "aws_iam_openid_connect_provider" "backplane" {
  lifecycle {
    enabled = var.create_oidc_provider
  }

  url            = var.workload_identity_federation.issuer
  client_id_list = [var.workload_identity_federation.audience]
}

# stable address — no [0] index, no try()/coalesce() fallback needed
locals {
  oidc_provider_arn = aws_iam_openid_connect_provider.backplane.arn
}
```

`lifecycle.enabled` keeps the resource's address stable regardless of the condition, so code
referencing it elsewhere doesn't need `[0]` indexing or a `try()`/`coalesce()` fallback between a
"created" and "not created" resource/data-source pair.

This applies to the "0 or 1" conditional-resource idiom only — not to genuine collections where
`count`/`for_each` intentionally produce more than one instance. Existing `count = condition ? 1 : 0`
examples elsewhere in this repo (e.g. `.agents/references/aws-backplane.md`) are not being
retrofitted as part of introducing this convention; apply `lifecycle.enabled` going forward.

<!-- scorecard-checks: provider_pinned -->
## Variable Conventions

- Always use `snake_case` for variable names: `monthly_budget_amount`, not `monthlyBudgetAmount`
- **Cloud-provider-specific variables** in `meshstack_integration.tf` must be **flat** (not grouped into a single object) and prefixed with the cloud provider name: `azure_tenant_id`, `aws_region`, `gcp_project_id`, `stackit_project_id`
- **Cross-cutting concerns** like workload identity federation settings may be grouped into an `object({})` typed variable (e.g. `variable "workload_identity"`) when the fields are logically inseparable
- **An optional feature** whose fields only mean something together may be one prefixed, nullable `object({})` variable whose null switches the feature off (e.g. `variable "stackit_network"` for the spoke landing zone). Keep whether it is null known at plan time, so callers build it with one ternary on a known condition
- Only `variable "meshstack"` and `variable "hub"` use shared `object({})` conventions across all integrations
- Every provider constraint floats inside one breaking-change line, with both bounds: `version = ">= 4.65.0, < 5"`. On 0.x a minor release carries the breaking changes, so the ceiling of a 0.x provider is the next minor: `version = ">= 0.29.1, < 0.30"`. The ceiling has only the segments of its line, because Dependabot raises it at that precision: `< 5` becomes `< 6`. A ceiling of `< 5.0.0` would become a patch ceiling such as `< 5.0.1`. Never `~>`, never an exact pin. This holds for **every** `required_providers` block in the module — both tiers (`backplane/` and `buildingblock/`, including nested submodules) and `meshstack_integration.tf`, in whichever file declares them (`versions.tf`, `provider.tf`, …).
  The floor stays loose so a root configuration that combines several hub modules resolves one version for all of them; a pin in either tier caps the whole configuration, which is how `modules/meshstack/noop` capped the e2e suite. The ceiling keeps a bare `>=` from taking the next major on the next `init`, which is how azurerm 5.0 reached buildingblock code written for 4.x. Every root that a building block definition runs commits its `.terraform.lock.hcl` as well, see [Dependency Lock File](#dependency-lock-file); other strict pinning belongs to the root configurations in foundation repositories.
  Dependabot raises only the ceiling, once a month in one pull request; the scorecard accepts a ceiling at a later line, and a person raises the floor when a module needs a newer release. meshcloud-dev and the smoke tests run `meshcloud/meshstack` from the snapshot of provider `main` through `dev_overrides`, so a breaking change of that provider shows there before anyone raises the bound. `tofu init` still resolves the constraint against the registry, so the floor names a published release.
- Terraform baseline: `>= 1.12.0` to cover OpenTofu v1.12.0 with `const` variable support (requires OpenTofu ≥ 1.12 or Terraform ≥ 1.15)

## Dependency Lock File

Every folder a building block definition runs from — each `buildingblock/`, and any other folder a
terraform implementation names in `repository_path` — commits its `.terraform.lock.hcl`. A folder of
another name needs its own exception in `.gitignore`, which ignores lock files elsewhere. The floating
constraints above stay: the lock file records the provider version the constraint resolved to and
the hashes of its packages. A provider release that is published again under the same version with
other content no longer matches those hashes, and only the lock file detects that.
The runner checks the lock file only for a definition that sets `enforce_lock_file = true`, see
[meshstack-integration.md](meshstack-integration.md#dependency-lock-file-enforce_lock_file).

Generate it with OpenTofu. Terraform records `registry.terraform.io` providers, which OpenTofu does
not match. Record the platforms of the runner images and of developers:

```sh
tofu init -backend=false
tofu providers lock -platform=linux_amd64 -platform=linux_arm64 -platform=darwin_arm64
```

`tofu init` keeps the versions a lock file records. After a constraint excluded one, it fails; then
start with `tofu init -upgrade -backend=false`. The lock file covers providers only. A module from outside the repository needs an exact `?ref=`.

`ci/validate_tf_full.sh` fails a pull request when such a folder has no lock file, when `tofu init`
changes it, when a provider has no `zh:` hash, or when a `constraints` line differs from what
`tofu init -upgrade` reports, which `tofu init` never corrects. `ci/validate_tf_full.sh
--fix-lock-files` repairs every lock file that fails this check. Locally both keep their provider
cache in `~/.cache/meshstack-hub/tf-plugins`. On a Dependabot pull request, which leaves the old `constraints` in a lock file,
`.github/workflows/dependabot-lock-files.yml` runs it and pushes the result.

<!-- scorecard-checks: try_explained -->
## Guarding Expressions with `try`

`try` swallows every error its expression can raise, including the typo. Each one carries a comment
saying what it swallows and why that is the right answer:

```hcl
locals {
  # `try` so that a run which produced no outputs at all fails on the status assertion, which says
  # what went wrong, rather than on evaluating this.
  resolved_tags = try(jsondecode(meshstack_building_block.this.status.outputs["tags"].value), {})
}
```

The comment sits directly above the `try`, or above the attribute that owns the expression when the
`try` is nested inside it. Prefer not needing it: a variable default, `optional()` or an explicit
`null` check says the same thing without hiding the next error too.

A `try` around an output read in a `.tftest.hcl` needs no comment: the
[e2e-test skill](../skills/e2e-test/SKILL.md#e2eteststftesthcl-conventions) requires it everywhere.

<!-- scorecard-checks: summary_output -->
## Summary Output

Every building block with an integration has a `summary` output, declared in the BBD with
`assignment_type = "SUMMARY"`, so meshPanel shows the result of a run.

meshPanel shows the summary in a small *Summary* card on the building block overview, below the
building block's display name as its title. The card renders a markdown heading at body size in
semibold, the same as that title, so bold text looks like one more heading and heading levels look
alike. Write every summary in this style:

- Short and to the point: what was created and how to reach it.
- No title line. The card already shows the display name as the title, so a title line repeats it.
- A simple building block has no sections: one table or a few lines. A summary with several distinct
  parts, mostly that of a reference architecture that creates several kinds of things, may use a few
  sections. A section heading is a single `#`, with nothing nested below it: no `##` or deeper. The
  content before the first section, usually the main table, stands without a heading.
- Tables are fine, and links to the created resources are wanted: the portal or console page, the
  repository, the URL of the created thing. In a table, put the value first and the link after it
  in parentheses: `` `${id}` ([Open in STACKIT Portal](${url})) ``.
- Keep a table value short. Where a cell holds two values, such as a name and an ID, separate them
  with an explicit `<br>` so the card breaks the line there and not in the middle of a value.
- No bold. Where a label needs a marker, use italic (`*Label*`). Values are plain text or code.
- Notes, such as the playground-mode notice, go at the end in one or two sentences.

```hcl
output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    VM `${var.name}` is running at `${stackit_public_ip.this.ip}`.

    | | |
    |---|---|
    | Server | `${stackit_server.this.server_id}` ([Open in STACKIT Portal](${local.server_url})) |
    | SSH | `ssh ${var.ssh_username}@${stackit_public_ip.this.ip}` |
  EOT
}
```

The scorecard flags a title line, a `##` or deeper heading and `**` in a summary heredoc or
`SUMMARY.md.tftpl`.

## Output Content: Inline Heredoc Over a Template File

Write a markdown output's content — the `summary` output most of all — **inline with a `<<-EOT`
heredoc** in `outputs.tf`, interpolating values directly, as in the example above. Most summaries
are a handful of lines, and a heredoc keeps the text next to the values it renders, with no second
file to open.

Reach for `templatefile("${path.module}/SUMMARY.md.tftpl", { … })` only when the content earns its
own file: it is long, it is reused, or it needs template directives (`%{ for … }`, `%{ if … }`) that
read better as a standalone `.tftpl`. A short summary clears none of those bars, so inline it. Some
older STACKIT modules still carry a `SUMMARY.md.tftpl` for a few lines of text; that is not the
pattern to copy.

This is a separate question from the BBD `readme` field, which has its own rule — always inline
`chomp(<<-EOT)`, never `file()` ([bbd-readme.md](bbd-readme.md)).

<!-- scorecard-checks: bbd_outputs_in_buildingblock -->
## Building Block Outputs Are Never Sensitive

Every output the BBD declares in `version_spec.outputs` is an `output` of the same name in
`buildingblock/`, and none is `sensitive = true`. meshStack shows every output in clear text, even
one marked sensitive; from v2.0.0 on, the building block runner writes a warning for it into the run
log. To hand a secret to the app team, write it to a vault or secrets manager, such as
[`stackit/secrets-manager`](../../modules/stackit/secrets-manager), and output only a reference to
it, such as its path or URL.

