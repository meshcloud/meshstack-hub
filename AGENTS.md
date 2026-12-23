# meshstack-hub — Agent Instructions

**Using hub modules for a user's meshStack, not changing this repository? Stop here.** Read the
[meshStack agent context](https://docs.meshcloud.io/agent-context/index.md) first, then the
[`meshstack-hub` skill](skills/meshstack-hub/SKILL.md). The rest of this file is for changing this
repository.

The canonical registry of OpenTofu building blocks for meshStack — an Artifactory-like catalog with
a UI at hub.meshcloud.io, and the monorepo for every IaC building block importable into any
meshStack instance.

Platform engineers can reference modules from the hub in their own IaC repositories and deploy
building block definitions, reference architectures and other assets to their own meshStack
instances. We call these customer repositories **foundation repositories**, because they are
typically owned by a cloud foundation team. A foundation repository references a module, it never
re-implements its logic. meshcloud maintains two public ones:

- [likvid-bank/likvid-cloudfoundation](https://github.com/likvid-bank/likvid-cloudfoundation) — the
  demo foundation of a fictional bank
- [meshcloud/trial-cloudfoundation](https://github.com/meshcloud/trial-cloudfoundation) — the
  foundation behind shared meshStack trials

**CI in this repo never runs `plan` or `apply`.** It runs `pre-commit run --all-files --hook-stage manual`
(`tofu fmt`, `terragrunt hcl fmt`, whitespace and line endings, shellcheck,
`ci/validate_modules.sh`), `task lint` (with tflint: rules in
`.tflint.hcl`; keep a finding on purpose with `# tflint-ignore: <rule>` above it) and the scorecard,
a report in a PR comment. Only an
[e2e run](.agents/skills/e2e-test/SKILL.md#verify-before-merging) shows a module works.

**CI owns the `BEGIN_TF_DOCS` sections of module READMEs.** After a merge, it runs
`ci/terraform_docs.sh` and pushes the result to `main`. Leave these sections as they are and do not
run terraform-docs. A PR comment shows what CI will change.

## Domain concepts

- **building block definition (BBD)** — published by a platform team, defining inputs, outputs and
  automation: a reusable tofu module to deploy, or a GitOps pipeline to execute.
- **building block (BB)** — an instance of a BBD consumed by an application team, with specific
  input and output values.
- **backplane** — what a BBD needs in order to create BB instances: typically cloud principals,
  permissions and shared resources.
- **hub module** — packages a backplane + BBD + BB module, so platform engineers can configure and
  deploy it to their meshStack instance.
- **reference architecture** — packages several hub modules and pre-configures them for one
  solution, for example a landing zone deployment.

## Layout

```
modules/<provider>/<service>/    backplane/, buildingblock/, meshstack_integration.tf, e2e/
reference-architectures/<cloud>-<capability>/
.agents/references/, .agents/skills/   agent instructions — authoritative, this file only routes
skills/meshstack-hub/            the skill for those who use hub modules
tools/scorecard/                 module and reference architecture maturity checks
website/                         public/assets/ is generated; never add files there by hand
```

`.agents/` is for those who **change** this repository. [`skills/meshstack-hub`](skills/meshstack-hub/SKILL.md)
is for those who **use** hub modules from their own repository. It is read outside this repository,
so it never links into `.agents/`. A change to how a module is used — the shape of
`meshstack_integration.tf`, the `hub` variable, how a version is pinned — updates that skill in the
same pull request. docs.meshcloud.io links to its headings, so rename a heading only together with
the docs.

## Instruction files — load the ones matching the files you touch

- `modules/*/*/**` — two-tier layout, `README.md` front-matter, logos, which readme the app team
  reads, tools of pre-run scripts and Terraform programs, checklist for new modules →
  [module-layout.md](.agents/references/module-layout.md). For the create/update workflow use the
  [`module` skill](.agents/skills/module/SKILL.md).
- `*/meshstack_integration.tf` — variable and block order, `variable "hub"` / `variable
  "meshstack"`, module sources and BBD `ref_name` pinned by `var.hub.git_ref`, BBD
  `terraform_version`, overridable catalog properties (`bbd_*`), `building_block_definition` output →
  [meshstack-integration.md](.agents/references/meshstack-integration.md)
- Any `.tf` declaring a `meshstack_*` resource — `*_ref` attributes, `meshstack_platform`
  lifecycle, run-status postcondition on every child building block →
  [meshstack-resources.md](.agents/references/meshstack-resources.md)
- Any `.tf` — OpenTofu-only toolchain, `lifecycle.enabled` over `count`, `snake_case`, provider
  versions floating inside one breaking-change line, the dependency lock file of a building block,
  commenting what a `try` swallows, the style of the `summary` output →
  [terraform-conventions.md](.agents/references/terraform-conventions.md)
- The app-team readme — the BBD `readme` field, or `**/buildingblock/APP_TEAM_README.md` →
  [bbd-readme.md](.agents/references/bbd-readme.md)
- `modules/<provider>/*/backplane/**` — identity and permissions →
  [aws](.agents/references/aws-backplane.md) ·
  [azure](.agents/references/azure-backplane.md) ·
  [gcp](.agents/references/gcp-backplane.md) ·
  [stackit](.agents/references/stackit-backplane.md)
- `modules/*/*/e2e/**` and every `*.tftest.hcl` — `e2e/` is the only place one runs →
  [`e2e-test` skill](.agents/skills/e2e-test/SKILL.md)
- `reference-architectures/**` — layout, README.md front-matter, tests, the scorecard's
  `--ref-archs` mode → [reference-architectures.md](.agents/references/reference-architectures.md)
- `**/*.dot` — Graphviz source plus committed SVG, rendered by `task diagrams` →
  [diagrams.md](.agents/references/diagrams.md)

## Always

- A comment carries what the code can't — a reason, a constraint, a tradeoff. Never restate a rule
  from these instruction files; link to it when the connection isn't obvious. Assume the reader has
  read them.
- Check a module you touched, and fix the module rather than the check:
  ```sh
  node tools/scorecard/scorecard.mjs --module=<provider>/<service> [--fix]
  node tools/scorecard/scorecard.mjs --changed-since=origin/main   # every module and reference architecture the branch changed
  ```
- Prototyping from a foundation repository may point a `source` at a local path
  (`../../../meshstack-hub/modules/<provider>/<service>/buildingblock`). Never commit that — switch
  back to the hub GitHub URL first.
- No trailing whitespace.
- Run `task lint` inside `nix develop` before you push a change to a shell script, a Python script or
  a workflow. It runs shellcheck, ruff, ty and actionlint on every shell and Python script and every
  workflow in the repo, module scripts included, and tflint on every Terraform root. CI runs it on
  every PR and also checks the workflows with `zizmor --offline --persona=auditor .`, which you can run
  in `nix develop` too.
