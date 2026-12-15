---
name: module
description: >
  Create or update a meshstack-hub building block module. Covers the full lifecycle: module
  structure, backplane identity (per cloud provider), BBD readme, and scorecard compliance.
  Use when asked to create a new module, add or fix a backplane, write the readme, or resolve
  scorecard violations. Not for using a hub module for a user's meshStack: read
  https://docs.meshcloud.io/agent-context/index.md and skills/meshstack-hub instead.
---

# Module Skill

This skill drives two workflows: **creating** a new building block module and **keeping modules up
to date** with the latest conventions (scorecard fixes). For backplane identity details and readme
conventions, see the reference files in `.agents/references/`.

---

## Workflow: Creating a New Module

1. **Determine scope** — identify the cloud provider and service name → module path `modules/<provider>/<service>/`

2. **Create the directory structure** (`.agents/references/module-layout.md`):
   ```
   modules/<provider>/<service>/
   ├── backplane/          # omit if no cloud-side setup needed
   ├── buildingblock/
   └── meshstack_integration.tf
   ```

3. **Implement `buildingblock/`** — `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, `provider.tf`, `README.md` (with YAML front-matter), `logo.png` or `logo.svg`
   - Commit a `.terraform.lock.hcl` generated with tofu (see [Dependency Lock File](../../references/terraform-conventions.md#dependency-lock-file))
   - `outputs.tf` has a `summary` output: short, with no title line, no bold and no heading below `#` (see [Summary Output](../../references/terraform-conventions.md#summary-output))

4. **Implement `backplane/`** (if needed) — read the provider-specific reference:
   - AWS → `.agents/references/aws-backplane.md`
   - Azure → `.agents/references/azure-backplane.md`
   - GCP → `.agents/references/gcp-backplane.md`
   - STACKIT → `.agents/references/stackit-backplane.md`

5. **Write the BBD readme** → `.agents/references/bbd-readme.md`

6. **Write `meshstack_integration.tf`** — follow `.agents/references/meshstack-integration.md`
   - Always add `lifecycle { ignore_changes = [ availability ] }` to every `meshstack_platform` resource (see `.agents/references/meshstack-resources.md`)
   - A backplane that federates takes issuer and audience from `modules/meshstack/runner-identity`, whose `ref` the definition pins, and its subject from `meshstack_building_block_definition.this.version_latest.workload_identity_federation`, never from the replicator entry of `meshstack_integrations` (see [Runner identity](../../references/meshstack-integration.md#runner-identity)). An AWS backplane takes all three from the module's `identities` (see [Trusted runners](../../references/meshstack-integration.md#trusted-runners))

7. **Validate**:
   ```sh
   terraform validate   # in buildingblock/ and backplane/ if present
   ```

8. **Run scorecard** and iterate until all checks pass:
   ```sh
   tools/scorecard/scorecard.mjs --module=<provider>/<service>
   ```

---

## Workflow: Fixing Scorecard Violations

1. **Identify violations**:
   ```sh
   tools/scorecard/scorecard.mjs --module=<provider>/<service>
   ```

2. **Get fix hints** — structured list of failing checks with references to the relevant docs:
   ```sh
   tools/scorecard/scorecard.mjs --module=<provider>/<service> --fix
   ```

3. **Apply fixes** — for each failing check, read the referenced section and fix the module. Work category by category: **Core → Integration → Backplane → Shared Practices → Testing**. Shared Practices are the checks reference architectures get as well.

4. **Verify** after each category:
   ```sh
   tools/scorecard/scorecard.mjs --module=<provider>/<service>
   ```
   Repeat until all checks show ✅.

5. **Commit**:
   ```
   fix(<provider>/<service>): resolve scorecard violations
   ```

### Scorecard fix notes

- **`logo` check**: requires `buildingblock/logo.png` or `buildingblock/logo.svg`. A PNG should be a 256×256 px, flat-design, white-background icon. `ci/validate_modules.sh` rejects anything larger than 512 px in either dimension. Generate with an AI image tool if missing, then run `bash ci/validate_modules.sh --fix` to resize and optimise it with `pngquant`.
- **`e2e_tests` / `e2e_tftest`**: creating a full e2e test is a larger task — check with the module owner before adding. See `.agents/skills/e2e-test/SKILL.md`.
- **Reference architectures** have their own mode, `--ref-archs` or `--ref-arch=<name>`, see
  `.agents/references/reference-architectures.md#scorecard`.
- **The scorecard is a report**, posted as a PR comment by `--changed-since=origin/<base>`, and
  never a gate: it exits non-zero only on a script error, such as an unknown module.
- **Never** fix a check by editing the check logic in `scorecard.mjs` — fix the module.

---

## Key references

| Topic | Reference |
|---|---|
| Module layout & documentation | `.agents/references/module-layout.md` |
| `meshstack_integration.tf` | `.agents/references/meshstack-integration.md` |
| meshStack provider resources | `.agents/references/meshstack-resources.md` |
| Terraform/OpenTofu coding conventions | `.agents/references/terraform-conventions.md` |
| BBD readme | `.agents/references/bbd-readme.md` |
| AWS backplane identity | `.agents/references/aws-backplane.md` |
| Azure backplane identity | `.agents/references/azure-backplane.md` |
| GCP backplane conventions | `.agents/references/gcp-backplane.md` |
| STACKIT backplane identity | `.agents/references/stackit-backplane.md` |
| E2E tests | `.agents/skills/e2e-test/SKILL.md` |
