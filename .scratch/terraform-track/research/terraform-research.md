# Terraform Track research: commands, Interview Questions, Lab ideas, AWS account facts

Date: 2026-12-13, revised 2026-12-14 for a real AWS account

Progress: revised for a real AWS account (2026-12-14): header, Part 3 (12 Labs on AWS) and Part 4 (AWS account facts) rewritten, [unverified] list updated (31 items). Parts 1 and 2 unchanged (they had no LocalStack mentions).

Scope: research input for the Terraform Track named in `.scratch/devops-trainer-mvp/spec.md` (listed there under Out of scope as a later Track), now run against a real AWS account. Levels: Beginner, Intermediate, Senior, aimed at senior DevOps interviews (5 to 10 years of experience). Vocabulary follows `GLOSSARY.md` (Track, Level, Lab, Break-and-fix Lab, Attempt, Solution, Interview Question, Key point, Model answer, Follow-up). Lab ideas follow the Lab folder shape in `tracks/docker/labs/` (`lab.yaml`, `lab.md`, `files/`, `setup.sh`, `check.sh` printing one JSON `Result` line per criterion, `solution.md`, `solution/`, optional `solution.sh`). Interview Questions follow `tracks/docker/interview/*.md` (frontmatter `id`, `track`, `level`, `title`; prompt; `## Key points`; `## Model answer`; `## Follow-ups`; `## Sources`).

**Decision (2026-12-14):** the Track uses a real AWS account; LocalStack was dropped. Since 2026-03-23 LocalStack ships one image that needs a per-Learner auth token even on the free Hobby plan (https://blog.localstack.cloud/localstack-for-aws-release-2026-03-0/ ; https://docs.localstack.cloud/aws/getting-started/auth-token/), and when the license server is unreachable it activates offline but must re-activate every 24 hours (same auth-token page). Verified on this host on 2026-12-13: the image exited with code 55, "License activation failed", without a token.

## Sources legend

- **[TF-CLI]** developer.hashicorp.com/terraform/cli/... (command reference)
- **[TF-LANG]** developer.hashicorp.com/terraform/language/... (configuration language)
- **[TF-GH]** github.com/hashicorp/terraform (CHANGELOG, release notes, issues)
- **[TF-AWS]** registry.terraform.io / github.com/hashicorp/terraform-provider-aws (AWS provider docs)
- **[AWS]** docs.aws.amazon.com and aws.amazon.com (service docs, API reference, pricing)
- **[TOFU]** opentofu.org/docs
- **[Q]** public page where an Interview Question (or close wording) was asked
- **[unverified]** a statement kept because it is useful, but not traced to a primary source during this research

Every claim carries its exact URL inline.

## Part 1: Commands

Current Terraform: v1.17.3 (2026-12-02); 1.17.0 shipped 2026-10-21 (https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md). `main` is 1.18.0, unreleased (https://github.com/hashicorp/terraform/blob/main/CHANGELOG.md). The repo's linter research already uses the `hashicorp/terraform:1.17.3` image.

### 1.0 Feature timeline (when each newer feature appeared)

| Version (date) | Feature | Source |
| --- | --- | --- |
| 0.15.2 | `plan`/`apply -replace=ADDRESS` (replaces `taint`) | https://developer.hashicorp.com/terraform/cli/commands/plan |
| 0.15.4 | `-refresh-only` planning mode (replaces `terraform refresh`) | https://developer.hashicorp.com/terraform/cli/commands/plan |
| 1.1.0 (2021-12-08) | `moved` blocks | https://github.com/hashicorp/terraform/blob/v1.1/CHANGELOG.md ; https://developer.hashicorp.com/terraform/language/modules/develop/refactoring |
| 1.2.0 | `precondition` / `postcondition` | https://github.com/hashicorp/terraform/blob/v1.2/CHANGELOG.md ; https://developer.hashicorp.com/terraform/language/expressions/custom-conditions |
| 1.3.0 | `moved` across module packages; `terraform import` needs at least an empty resource block (`-allow-missing-config` removed) | https://github.com/hashicorp/terraform/blob/v1.3/CHANGELOG.md |
| 1.4.0 | `terraform workspace select -or-create` | https://github.com/hashicorp/terraform/blob/v1.4/CHANGELOG.md |
| 1.5.0 (2023-06-12) | `import` blocks; `plan -generate-config-out=PATH`; `check` blocks | https://github.com/hashicorp/terraform/blob/v1.5/CHANGELOG.md |
| 1.6.0 (2023-10-04) | `terraform test` GA with `.tftest.hcl` and `run` blocks; S3 backend `endpoints` block and `AWS_ENDPOINT_URL_*` env vars; BUSL 1.1 licence applies from 1.6.0 | https://github.com/hashicorp/terraform/blob/v1.6/CHANGELOG.md ; https://github.com/hashicorp/terraform/blob/main/LICENSE |
| 1.7.0 (2024-01-17) | `removed` blocks; `for_each` in `import` blocks; `mock_provider`, `override_resource`, `override_data`, `override_module` in tests | https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md |
| 1.8.0 | `moved` between different resource types when the provider supports it | https://github.com/hashicorp/terraform/blob/v1.8/CHANGELOG.md |
| 1.9.0 | destroy-time provisioners in `removed` blocks; `moved` from `null_resource` to `terraform_data` | https://github.com/hashicorp/terraform/blob/v1.9/CHANGELOG.md |
| 1.10.0 (2024-11-27) | ephemeral resources and values; S3 backend native locking (`use_lockfile`) added | https://github.com/hashicorp/terraform/blob/v1.10/CHANGELOG.md |
| 1.11.0 (2025-02-27) | write-only attributes; S3 native locking GA and DynamoDB arguments deprecated; `test -junit-xml` GA | https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md |
| 1.12.0 (2025-05-14) | `import` blocks by `identity` (mutually exclusive with `id`); `test -parallelism` | https://github.com/hashicorp/terraform/blob/v1.12/CHANGELOG.md |
| 1.13.0 (2025-08-20) | `terraform stacks` command | https://github.com/hashicorp/terraform/blob/v1.13/CHANGELOG.md |
| 1.14.0 (2025-11-19) | `list` resources in `*.tfquery.hcl` and `terraform query`; `action` blocks with `-invoke` | https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md |
| 1.15.0 (2026-04-29) | `deprecated` on variables and outputs; `validate` checks the `backend` block; variables and locals in module `source`/`version` | https://github.com/hashicorp/terraform/blob/v1.15/CHANGELOG.md |
| 1.16.0 (2026-08-26) | `state show -json`; `lifecycle { destroy = false }` on resources; `import` blocks inside modules; `graph -format=mermaid`; `workspace list -json`; `console -scope` | https://github.com/hashicorp/terraform/blob/v1.16/CHANGELOG.md ; https://developer.hashicorp.com/terraform/cli/commands/state/show |
| 1.17.0 (2026-10-21) | `-minimal-refresh`; Terraform Policy GA (`-policies` on plan, apply, query); variables in provider requirements | https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md |

### 1.1 Beginner

| Command | Flags that matter | Realistic use | Source |
| --- | --- | --- | --- |
| `terraform init` | `-upgrade` (newest provider and module versions within constraints, rewrites the lock file), `-backend=false` (skip the backend, enough for `validate`), `-input=false`, `-get=false` | First run in a fresh clone; `init -backend=false` in a lint job | https://developer.hashicorp.com/terraform/cli/commands/init |
| `terraform fmt` | `-check` (exit 0 only when formatted, lists bad files), `-recursive` (subdirectories too), `-diff` (show changes), `-write=false` | CI gate: `terraform fmt -check -recursive -diff` | https://developer.hashicorp.com/terraform/cli/commands/fmt |
| `terraform validate` | `-json` (`valid`, `error_count`, `warning_count`, `diagnostics[]` with ranges); needs an initialized dir; does not call provider APIs or read remote state | Editor and pre-commit check; the app's validation endpoint | https://developer.hashicorp.com/terraform/cli/commands/validate |
| `terraform plan` | `-out=FILE` (saved plan, opaque format, sensitive values in clear text), `-var 'k=v'` (no spaces around `=`), `-var-file=FILE` | Review a change before apply | https://developer.hashicorp.com/terraform/cli/commands/plan |
| `terraform apply` | no argument: plan then prompt; with `PLANFILE`: apply exactly that plan with no prompt, and no other planning options allowed; `-auto-approve` (also skips approval of destroys) | Apply after reviewing; `apply tfplan` in CI | https://developer.hashicorp.com/terraform/cli/commands/apply |
| `terraform destroy` | alias of `apply -destroy`; `plan -destroy` previews it | Tear down a Lab or ephemeral env | https://developer.hashicorp.com/terraform/cli/commands/plan (destroy mode) |
| `terraform output` | `-json` (object keyed by output), `-raw NAME` (strings, numbers, bools only; good for shell); both print `sensitive` values in clear text; `ephemeral` outputs omitted entirely | `BUCKET=$(terraform output -raw bucket_name)` in a script | https://developer.hashicorp.com/terraform/cli/commands/output |
| `terraform show` | `-json` on a saved plan gives plan, config and prior state as JSON (format: https://developer.hashicorp.com/terraform/internals/json-format); sensitive values shown in plain text; plan must not be made with `-refresh=false` | `terraform show -json tfplan > plan.json` for policy checks or `jq` grading | https://developer.hashicorp.com/terraform/cli/commands/show |
| `terraform state list` | address filter (`aws_s3_bucket.b`, `module.net`), `-id=ID` (find which address holds a cloud ID) | "Is it in state?" | https://developer.hashicorp.com/terraform/cli/commands/state/list |
| `terraform state show ADDR` | one instance; quote `for_each` addresses `'aws_s3_bucket.b["logs"]'`; `-json` since 1.16 | Read the real attributes Terraform recorded | https://developer.hashicorp.com/terraform/cli/commands/state/show |
| `terraform version` | `-json` (1.17 adds `format_version` to the JSON) | Prove which binary CI used | https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md |

### 1.2 Intermediate

| Command | Flags that matter | Realistic use | Source |
| --- | --- | --- | --- |
| `terraform init` (backends) | `-backend-config=FILE or k=v` (partial config, keeps credentials and per-env bucket names out of code; values end up in `.terraform` and plan files), `-reconfigure` (ignore the old backend, no migration), `-migrate-state` (copy state to the new backend), `-force-copy` (answer yes, implies `-migrate-state`) | `init -backend-config=env/prod.s3.tfbackend`; moving local state to S3 | https://developer.hashicorp.com/terraform/cli/commands/init ; https://developer.hashicorp.com/terraform/language/backend/s3 |
| `terraform plan -detailed-exitcode` | exit 0 no changes, 1 error, 2 changes present | Nightly drift job; Lab check for "no changes" | https://developer.hashicorp.com/terraform/cli/commands/plan |
| `terraform plan -refresh-only` / `apply -refresh-only` | plan that only updates state and outputs to match reality; reviewable, unlike the deprecated `terraform refresh` (which could wipe state on bad credentials without asking) | Accept out-of-band changes into state after review | https://developer.hashicorp.com/terraform/cli/commands/refresh ; https://developer.hashicorp.com/terraform/cli/commands/plan |
| `terraform plan -refresh=false` | skip refresh; ignores external changes | Speed in a huge state when you know nothing drifted | https://developer.hashicorp.com/terraform/cli/commands/plan |
| `-replace=ADDR` (plan/apply) | force replacement of one instance; replaces `taint`, which is deprecated ("add the `-replace` option to your `terraform apply` command") | Recreate a corrupted instance without touching config | https://developer.hashicorp.com/terraform/cli/commands/taint |
| `terraform taint` / `untaint` | deprecated; marks the object for replacement in state (no plan review) | Recognise in legacy runbooks | https://developer.hashicorp.com/terraform/cli/commands/taint |
| `terraform import ADDR ID` | one address per run; at least an empty `resource` block required since 1.3; module and `for_each` addresses need quoting | One-off adoption on old versions | https://developer.hashicorp.com/terraform/cli/commands/import ; https://github.com/hashicorp/terraform/blob/v1.3/CHANGELOG.md |
| `import` block | `to`, `id` (must be known at plan) or `identity` (1.12), `for_each` (1.7), `provider`; plannable, reviewed in `plan`, works in CI | Adopt a bucket created by hand | https://developer.hashicorp.com/terraform/language/block/import ; https://github.com/hashicorp/terraform/blob/v1.5/CHANGELOG.md |
| `plan -generate-config-out=PATH` | writes HCL for `import` blocks that have no `resource` block; PATH must not exist; marked experimental | Bootstrap config for 40 imported buckets, then edit | https://developer.hashicorp.com/terraform/cli/commands/plan ; https://github.com/hashicorp/terraform/blob/v1.5/CHANGELOG.md |
| `moved` block | `from`, `to`; renames, `count` to `for_each` keys, into a module, module rename; keep old blocks (removing one is a breaking change for module users); no resource-to-data moves | Refactor with zero destroys | https://developer.hashicorp.com/terraform/language/modules/develop/refactoring |
| `removed` block | `from`, `lifecycle { destroy = false }` forgets without destroying, `destroy = true` (default) destroys; destroy-time provisioners (1.9) | Hand a resource to another team or stack | https://developer.hashicorp.com/terraform/language/block/removed ; https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md |
| `terraform state mv SRC DST` | `-dry-run`; quoting for `[0]` and `["key"]`; superseded for most cases by `moved` (1.1+) | Emergency rename when you cannot ship a `moved` block | https://developer.hashicorp.com/terraform/cli/commands/state/mv |
| `terraform state rm ADDR` | `-dry-run`; forgets without destroying; the docs recommend `removed` blocks instead (reviewable, many at once) | Same as `removed`, outside a plan | https://developer.hashicorp.com/terraform/cli/commands/state/rm |
| `terraform workspace new / select / list / show / delete` | `select -or-create` (1.4); `delete` refuses a non-empty workspace without `-force` (leaves dangling resources) and refuses the current one; `list -json` (1.16); `terraform.workspace` in expressions | Short-lived copy for a feature branch | https://developer.hashicorp.com/terraform/cli/commands/workspace/select ; https://developer.hashicorp.com/terraform/cli/commands/workspace/delete ; https://developer.hashicorp.com/terraform/language/state/workspaces |
| `terraform console` | reads state and holds a lock; `-plan` evaluates against a fresh plan; pipe expressions on stdin; `-scope=module.x` (1.16) | Try a `for` expression or `cidrsubnet` before writing it | https://developer.hashicorp.com/terraform/cli/commands/console |
| `terraform providers` / `providers lock` | `lock -platform=linux_amd64 -platform=darwin_arm64` records hashes for every platform the team uses; `-fs-mirror`, `-net-mirror` | Fix "checksum mismatch" on a Mac after a Linux CI init | https://developer.hashicorp.com/terraform/cli/commands/providers/lock ; https://developer.hashicorp.com/terraform/language/files/dependency-lock |
| `terraform test` | `.tftest.hcl` in the root or `tests/`; `run` blocks with `command = plan` or `apply` (default, real resources, destroyed after the file in reverse run order); `assert`, `expect_failures`, `variables`; flags `-filter`, `-test-directory`, `-verbose`, `-json`, `-junit-xml` (GA 1.11), `-parallelism` (1.12) | Unit-test a module's variable validation with `command = plan` | https://developer.hashicorp.com/terraform/language/tests ; https://developer.hashicorp.com/terraform/cli/commands/test |
| `mock_provider` / `override_resource` / `override_data` / `override_module` | 1.7+; fake provider so `apply` runs without a cloud account; `override_during = plan` (1.11); mock ephemeral resources (1.17) | Run module tests in CI with no AWS credentials | https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md ; https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md |

### 1.3 Senior

| Command | Flags that matter | Realistic use | Source |
| --- | --- | --- | --- |
| `terraform init -lockfile=readonly` | do not change `.terraform.lock.hcl` but verify checksums; conflicts with `-upgrade` | CI must use exactly the reviewed provider versions | https://developer.hashicorp.com/terraform/cli/commands/init |
| `plan -out` then `apply PLANFILE` | the plan is the reviewed artifact; apply refuses extra planning options; plan file contains secrets in clear text, so store it as a protected CI artifact | Two-stage pipeline: plan on PR, apply the same file after approval | https://developer.hashicorp.com/terraform/cli/commands/plan ; https://developer.hashicorp.com/terraform/cli/commands/apply |
| `plan -json` / `show -json PLANFILE` | `plan -json` is the streaming machine UI (implies `-input=false`); `show -json` is the full plan document for OPA/conftest, Sentinel or a custom gate | Feed `resource_changes[].change.actions` to a policy that blocks `delete` | https://developer.hashicorp.com/terraform/cli/commands/plan ; https://developer.hashicorp.com/terraform/internals/json-format |
| `plan -target=ADDR` | "exceptional circumstances only, such as recovering from mistakes"; routine use leads to undetected drift | Break a dependency cycle during an incident | https://developer.hashicorp.com/terraform/cli/commands/plan |
| `plan -lock-timeout=5m`, `-lock=false`, `-parallelism=n` | wait for the lock instead of failing (default `0s`); `-lock=false` is "dangerous"; parallelism default 10 | Two pipelines on one state; throttle a rate-limited API | https://developer.hashicorp.com/terraform/cli/commands/plan |
| `terraform force-unlock LOCK_ID` | `-force` skips the prompt; does not modify infrastructure; only after proving the holder is dead | CI runner killed mid-apply left a lock | https://developer.hashicorp.com/terraform/cli/commands/force-unlock |
| `terraform state pull` / `state push` | `pull` prints raw state (upgraded to the current format) to stdout; `push` refuses a different lineage or a lower serial than remote unless `-force` ("not recommended") | Back up before surgery: `state pull > backup.tfstate`; restore a known-good copy | https://developer.hashicorp.com/terraform/cli/commands/state/pull ; https://developer.hashicorp.com/terraform/cli/commands/state/push |
| `terraform graph` | DOT output, `-type=plan|plan-refresh-only|plan-destroy|apply`, `-plan=FILE`, `-draw-cycles`, `-format=mermaid` (1.16); not covered by the 1.x compatibility promise, so not for automation | Debug a cycle error: `terraform graph -type=plan -draw-cycles | dot -Tpng > g.png` | https://developer.hashicorp.com/terraform/cli/commands/graph ; https://github.com/hashicorp/terraform/blob/v1.1/CHANGELOG.md |
| `plan -minimal-refresh` | refresh only resources with proposed changes (1.17) | Faster plans on huge states; know the drift trade-off | https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md |
| `-policies=DIR` (plan, apply, query) | Terraform Policy GA in 1.17 | Policy as code in the CLI, without HCP Terraform | https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md (policy language details **[unverified]**, not read) |
| `check` blocks / `precondition` / `postcondition` / variable `validation` | validation 0.13, pre/postconditions 1.2, `check` 1.5; only `check` does not block (warning) | Assert an endpoint answers after apply without failing the run | https://developer.hashicorp.com/terraform/language/expressions/custom-conditions ; https://developer.hashicorp.com/terraform/language/block/check |
| `ephemeral` resources, `ephemeral = true` variables, write-only `*_wo` arguments | ephemeral values never written to plan or state (1.10); write-only attributes (1.11) | Pass a DB password without it landing in state | https://developer.hashicorp.com/terraform/language/state/sensitive-data |
| `terraform query` / `list` blocks | 1.14; find existing infrastructure and optionally generate import config | Bulk adoption of unmanaged resources | https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md |

### 1.4 OpenTofu differences worth knowing

- **Licence:** Terraform 1.6.0 and later is under the Business Source License 1.1 (Change License MPL 2.0 after four years), licensor now IBM (https://github.com/hashicorp/terraform/blob/main/LICENSE). OpenTofu is the MPL fork (**[unverified]**: the licence page on opentofu.org was not fetched).
- **State encryption** (OpenTofu only, since 1.7): encrypts state and plan files at rest with `pbkdf2`, `aws_kms`, `gcp_kms`, `azure_vault`, `openbao` or `external` key providers and the `aes_gcm` method; migrate with an `unencrypted` `fallback` (https://opentofu.org/docs/language/state/encryption/ ; https://opentofu.org/blog/opentofu-1-7-0/). Terraform has no equivalent; it relies on the backend's encryption (`encrypt = true` on S3: https://developer.hashicorp.com/terraform/language/backend/s3).
- **`-exclude`** (OpenTofu 1.9): the inverse of `-target`; cannot be combined with `-target` (https://opentofu.org/docs/v1.9/cli/commands/plan/ ; https://opentofu.org/docs/v1.9/intro/whats-new/). Terraform has only `-target`.
- **`removed` blocks and `for_each` import blocks** arrived in OpenTofu 1.7 as in Terraform 1.7 (https://opentofu.org/docs/v1.7/intro/whats-new/). Provider `for_each` is OpenTofu 1.9 (https://opentofu.org/blog/opentofu-1-9-0/).
- **Registry:** OpenTofu uses its own registry by default (**[unverified]**, not fetched); lock files written by one tool may record hashes from a different registry.

## Part 2: Interview Questions

Each entry maps onto one `tracks/<track>/interview/<id>.md` file: the bold prompt is the body text, "Key points" is `## Key points`, the Follow-up is one `###` under `## Follow-ups`, and "Asked in" plus the cited URLs go under `## Sources`. The Model answer is not drafted here. Ids use a `tf-` prefix like `docker-` in the Docker Track.

Question sources (public pages, fetched 2026-12-13; short names used below):
- **[DC]** DataCamp, "Top 29 Terraform Interview Questions and Answers (2026)": https://www.datacamp.com/blog/terraform-interview-questions
- **[CSS]** Cloud Soft Solutions, "Terraform Interview Questions 2026: Fresher to L3" (60 questions incl. 12 scenarios): https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- **[AV]** "Terraform Scenario-Based Interview Questions: 8 Questions..." (Substack, public): https://arvindverma021.substack.com/p/terraform-scenario-based-interview
- **[BA]** bregman-arie/devops-exercises, Terraform: https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- **[RG]** rohitg00/devops-interview-questions PR #9 (Terraform scenario questions): https://github.com/rohitg00/devops-interview-questions/pull/9
- **[DH-lock]** https://discuss.hashicorp.com/t/macos-error-error-acquiring-the-state-lock/37381 ; **[DH-lockuse]** https://discuss.hashicorp.com/t/state-locking-rigth-way-to-use-it/24642 ; **[DH-hash]** https://discuss.hashicorp.com/t/provider-lock-hash-list-value-changed/53415 ; **[DH-409]** https://discuss.hashicorp.com/t/error-writing-state-file-error-uploading-state-409-conflict/69224

Reddit could not be searched from this environment (the search tool refused the domain), so no Reddit threads are cited.

Count: 8 Beginner, 12 Intermediate, 11 Senior (31).

### Beginner

#### B1. `tf-state-lost`: "Someone deleted terraform.tfstate. Why can't Terraform just work it out?"
**Prompt:** A teammate deleted the local `terraform.tfstate` for a small project and says Terraform will rediscover everything on the next plan. What actually happens, and why does Terraform keep state at all?
**Asked in:** [AV] "What Happens If Terraform State Is Lost?"; [CSS] "What is Terraform state and why does it matter?"; [BA] "Why storing state file locally on your computer may be problematic?"
**Key points:**
- State holds the bindings between real objects and resource addresses in the configuration, plus metadata and cached attributes for performance (https://developer.hashicorp.com/terraform/language/state).
- Without state, Terraform has no binding, so the next plan proposes to create every resource again; creates can fail on name clashes or make duplicates (same binding logic as `state rm`: https://developer.hashicorp.com/terraform/cli/commands/state/rm).
- Local state lives in `terraform.tfstate` with the previous version in `terraform.tfstate.backup`, the first thing to restore from (https://developer.hashicorp.com/terraform/language/state).
- Recovery is adoption, not recreation: `import` blocks or `terraform import` re-bind existing objects (https://developer.hashicorp.com/terraform/language/import).
- Prevention: a remote backend with versioning; the S3 backend docs say "It is highly recommended that you enable Bucket Versioning" for recovery (https://developer.hashicorp.com/terraform/language/backend/s3).
**Follow-up:** *Does `terraform plan -refresh-only` rebuild lost state?* No. Refresh updates objects already bound in state; it cannot discover unbound ones (https://developer.hashicorp.com/terraform/cli/commands/plan, refresh-only mode).

#### B2. `tf-state-in-git`: "Why not just commit the state file to Git?"
**Prompt:** A small team keeps `terraform.tfstate` in the Git repo so everyone has it. What goes wrong, and what should they do instead?
**Asked in:** [BA] "Why storing the state in versioned control repo is not a good idea?"; [CSS] "Why is state sensitive, and how do you protect it?"
**Key points:**
- State can contain secrets; storing it in version control without locking and access control can lead to data loss or exposure (https://developer.hashicorp.com/terraform/language/state).
- `sensitive = true` only redacts CLI output; the value is still in state and plan files (https://developer.hashicorp.com/terraform/language/state/sensitive-data).
- Git gives no locking, so two people can apply from different copies; a backend that supports locking locks state for every write (https://developer.hashicorp.com/terraform/language/state/locking).
- Use a remote backend (for example S3 with `use_lockfile = true`, `encrypt = true`, versioning) and restrict who can read it (https://developer.hashicorp.com/terraform/language/backend/s3).
- Move the existing state with `terraform init -migrate-state` after adding the backend block (https://developer.hashicorp.com/terraform/cli/commands/init).
**Follow-up:** *Is `.terraform.lock.hcl` the same kind of file?* No: the dependency lock file should be committed, because it records provider versions and hashes for review (https://developer.hashicorp.com/terraform/language/files/dependency-lock).

#### B3. `tf-lock-file`: "Should `.terraform.lock.hcl` be committed?"
**Prompt:** A new joiner sees `.terraform.lock.hcl` change after `terraform init` and wants to add it to `.gitignore`. What is the file for, and what should the team do?
**Asked in:** [CSS] "What is the .terraform.lock.hcl file and should it be committed?"; [DH-hash] "Provider lock hash list value changed"
**Key points:**
- It records, per provider, the selected `version`, the `constraints` considered, and `hashes` (`h1:` and `zh:`) (https://developer.hashicorp.com/terraform/language/files/dependency-lock).
- Commit it so provider changes go through code review (same page).
- `init` reuses the recorded version; only `init -upgrade` picks the newest version allowed by the constraints and rewrites the hashes (same page).
- A package matching none of the recorded checksums makes `init` fail (trust on first use) (same page).
- Modules are not locked; pin module versions with exact constraints (same page).
- For mixed laptops and CI, `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` records hashes for each platform (https://developer.hashicorp.com/terraform/cli/commands/providers/lock).
**Follow-up:** *How do you make CI fail rather than silently change the lock file?* `terraform init -lockfile=readonly` verifies checksums but refuses to change the file (https://developer.hashicorp.com/terraform/cli/commands/init).

#### B4. `tf-count-vs-for-each`: "Three buckets with count, and you remove the middle one"
**Prompt:** `aws_s3_bucket.b` uses `count = length(var.names)` with `["logs", "assets", "backups"]`. You remove `"assets"`. What does the plan show, and how would you write it instead?
**Asked in:** [DC] "What is the difference between count and for_each?"; [CSS] "count vs for_each: what is the difference and when do you use each?" and the scenario "removing one item from a list makes the plan destroy and recreate five unrelated instances"; [RG] "Difference between count and for_each?"; [BA] "What's a for_each loop? How is it different from count?"
**Key points:**
- `count` instances are addressed by integer index from 0 (`b[0]`, `b[1]`) (https://developer.hashicorp.com/terraform/language/meta-arguments/count).
- Removing a middle element shifts later elements to new indexes, so Terraform plans to change or replace them (inference from index addressing on the same page; the page itself does not describe the shift: **[unverified]** wording, demonstrate in a Lab).
- `for_each` takes a map or a set of strings and addresses instances by key (`b["logs"]`), so removing one key affects only that instance (https://developer.hashicorp.com/terraform/language/meta-arguments/for_each).
- Use `for_each` when instances need distinct values not derivable from an index; `count` for near-identical copies or an on/off toggle (`count = var.enabled ? 1 : 0`) (same pages).
- `for_each` keys must be known at plan time and cannot be sensitive (https://developer.hashicorp.com/terraform/language/meta-arguments/for_each).
**Follow-up:** *You already have `count` in production. How do you switch without recreating?* `moved { from = aws_s3_bucket.b[0] to = aws_s3_bucket.b["logs"] }` per instance (https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).

#### B5. `tf-read-a-plan`: "The plan says `-/+` on a resource you only renamed a tag on"
**Prompt:** `terraform plan` shows `-/+ resource "aws_db_instance" "main"` with "forces replacement" after a small change. How do you read this, and what do you do before applying?
**Asked in:** [CSS] "What causes a forced replacement, and how do you spot it in a plan?"; [AV] "Terraform Plan Shows Unexpected Changes. What Would You Do?"
**Key points:**
- `plan` is the review step; save it with `-out` so apply runs exactly what was reviewed (https://developer.hashicorp.com/terraform/cli/commands/plan).
- `-/+` means destroy then create; plan annotates why (deletion reasons were added in 1.1) (https://github.com/hashicorp/terraform/blob/v1.1/CHANGELOG.md). Which arguments force replacement is decided by the provider schema (**[unverified]**: provider docs per resource).
- `create_before_destroy` reverses the order when the replacement can coexist (https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
- `prevent_destroy = true` makes Terraform reject such a plan for critical objects (same page).
- `terraform show -json tfplan` lists `resource_changes[].change.actions` such as `["delete","create"]` for automated checks (https://developer.hashicorp.com/terraform/cli/commands/show ; https://developer.hashicorp.com/terraform/internals/json-format).
**Follow-up:** *The change came from someone editing the console, not from you. What then?* That is drift: inspect with `plan -refresh-only` and decide whether to codify or revert (https://developer.hashicorp.com/terraform/cli/commands/plan).

#### B6. `tf-validate-vs-plan`: "CI runs `validate` and passes, but `plan` fails. Why?"
**Prompt:** Your CI runs `terraform fmt -check` and `terraform validate`, both green, yet the first `plan` fails. What does each command check, and in what order should a pipeline run them?
**Asked in:** [CSS] "Walk through the core workflow: init, plan, apply and destroy."; [BA] "How do you test and lint modules during development?" (adapted)
**Key points:**
- `fmt -check` only checks formatting; exit 0 when formatted, non-zero and a file list otherwise; add `-recursive` for subdirectories (https://developer.hashicorp.com/terraform/cli/commands/fmt).
- `validate` checks syntax and internal consistency (attribute names, types) but "does not validate remote services, such as remote state or provider APIs" (https://developer.hashicorp.com/terraform/cli/commands/validate).
- `validate` needs an initialized directory; `init -backend=false` avoids touching the backend (same page).
- `plan` calls the provider APIs, reads state and evaluates variables, so credentials, missing values, unknown `for_each` keys and preconditions fail there (https://developer.hashicorp.com/terraform/cli/commands/plan ; https://developer.hashicorp.com/terraform/language/expressions/custom-conditions).
- `validate -json` gives `valid`, `error_count`, `diagnostics[]` with line ranges for annotations (https://developer.hashicorp.com/terraform/cli/commands/validate).
**Follow-up:** *Where does tflint fit?* It adds rules validate lacks, such as unused variables and a missing `required_version` (measured in `.scratch/devops-trainer-mvp/research/linter-toolchain.md`; tflint docs: https://github.com/terraform-linters/tflint).

#### B7. `tf-sensitive-variable`: "You marked the password `sensitive`. Is it safe now?"
**Prompt:** A module takes `db_password` with `sensitive = true` and outputs a connection string marked `sensitive`. A reviewer says the secret is now protected. Is it?
**Asked in:** [BA] "What is the effect of setting variable as sensitive?" and "True or False? If you pass secrets with environment variables, they are not visible in your state file"; [DC] "How do you handle secrets management in Terraform?"
**Key points:**
- `sensitive` redacts values in CLI output only (https://developer.hashicorp.com/terraform/language/state/sensitive-data).
- Values are still stored in state and plan files in plain text (same page; plan files: https://developer.hashicorp.com/terraform/cli/commands/plan, `-out`).
- `terraform output -json` and `-raw` print sensitive values in plain text (https://developer.hashicorp.com/terraform/cli/commands/output); so does `terraform show -json` (https://developer.hashicorp.com/terraform/cli/commands/show).
- Passing the value through `TF_VAR_` env vars does not change that: the value is in state if a resource stores it (consequence of the same rule; **[unverified]** as a quoted statement).
- To keep it out of state: `ephemeral = true` variables (1.10+) and write-only `_wo` arguments (1.11+), or let the service generate and store the secret (https://developer.hashicorp.com/terraform/language/state/sensitive-data).
**Follow-up:** *Can a sensitive value drive `for_each`?* No; sensitive values cannot be `for_each` arguments (https://developer.hashicorp.com/terraform/language/meta-arguments/for_each).

#### B8. `tf-provider-pinning`: "A new AWS provider major version broke Monday's plan"
**Prompt:** Nobody changed the code, but Monday's CI plan fails because a new AWS provider major version was released. How do you pin providers, and who should pin what?
**Asked in:** [CSS] "What is a provider, and how do you pin provider versions?" and "How do you manage Terraform and provider versions across many repositories?"
**Key points:**
- Declare providers in `required_providers` with a `version` constraint (https://developer.hashicorp.com/terraform/language/providers/requirements).
- Reusable modules declare a minimum (`>=`); the root module caps the maximum, for example `~> 5.0`, which lets only the rightmost component increase (same page).
- The committed lock file makes `init` reuse the recorded version even when a newer one matches; without it CI picks the newest (https://developer.hashicorp.com/terraform/language/files/dependency-lock).
- Upgrades become deliberate: `init -upgrade` on a branch, review the lock-file diff and the plan (same page; https://developer.hashicorp.com/terraform/cli/commands/init).
- Pin the Terraform CLI too with `required_version` (**[unverified]**: the `terraform` block reference was not fetched; tflint flags its absence per the linter research).
**Follow-up:** *Why not `~>` in a shared module?* It forces every consumer to upgrade modules in lockstep; give a minimum and let the root set the maximum (https://developer.hashicorp.com/terraform/language/providers/requirements).

### Intermediate

#### I1. `tf-concurrent-apply`: "Two engineers run `terraform apply` at the same time"
**Prompt:** Two engineers run `terraform apply` against the same S3-backed state within seconds of each other. What happens, and what guarantees it?
**Asked in:** [DC] "Two engineers run terraform apply at the same time. What happens?"; [CSS] "What is state locking, and how does it work on S3 today?"; [BA] "Explain State Locking"; [DH-lockuse]
**Key points:**
- With a locking backend, Terraform locks state for every operation that could write it; if it cannot get the lock it stops (https://developer.hashicorp.com/terraform/language/state/locking).
- `-lock-timeout=DURATION` makes the second run wait and retry instead of failing at once (default `0s`) (https://developer.hashicorp.com/terraform/cli/commands/plan).
- S3 backend: `use_lockfile = true` writes `<key>.tflock` next to the state; native S3 locking was added in 1.10 and is GA in 1.11 (https://developer.hashicorp.com/terraform/language/backend/s3 ; https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md).
- DynamoDB locking (`dynamodb_table`) is deprecated and "will be removed in a future minor version"; both can run together during migration (https://developer.hashicorp.com/terraform/language/backend/s3).
- `-lock=false` is "dangerous if others might concurrently run commands" (https://developer.hashicorp.com/terraform/cli/commands/plan).
- The lock prevents simultaneous writes, not a stale reviewed plan; that is why apply of a saved plan re-checks state (see S6).
**Follow-up:** *What IAM permissions does the S3 lock need?* `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject` on the `.tflock` object (https://developer.hashicorp.com/terraform/language/backend/s3).

#### I2. `tf-drift`: "Someone changed the security group in the console"
**Prompt:** During an incident someone added an ingress rule and resized an instance in the AWS console. How do you find out, and how do you reconcile it?
**Asked in:** [AV] "Someone Manually Changed AWS Infrastructure. What Happens?"; [CSS] "What is drift, and how do you detect and handle it?" and the console-change scenario; [DC] "What is drift detection in Terraform, and how can it be addressed?"
**Key points:**
- A normal plan refreshes first, so it shows the change as an update back to the configuration (https://developer.hashicorp.com/terraform/cli/commands/plan, `-refresh=false` disables that).
- `terraform plan -refresh-only` shows only what changed outside Terraform; `apply -refresh-only` accepts it into state after review (https://developer.hashicorp.com/terraform/cli/commands/plan).
- `terraform refresh` is deprecated because it updates state with no review; bad credentials could make it drop everything (https://developer.hashicorp.com/terraform/cli/commands/refresh).
- Decide per change: keep it (write it into code, then plan is empty) or revert it (apply the code).
- Detect on a schedule: `plan -detailed-exitcode` returns 2 when there are changes (https://developer.hashicorp.com/terraform/cli/commands/plan).
- `ignore_changes` only for attributes another process owns on purpose, not to hide drift (https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
**Follow-up:** *Why might `-target` make drift worse?* Routine `-target` "can lead to undetected configuration drift" (https://developer.hashicorp.com/terraform/cli/commands/plan).

#### I3. `tf-count-to-for-each`: "Refactor `count` to `for_each` with zero destroys"
**Prompt:** You want to move 12 production subnets from `count` to `for_each` keyed by AZ name. How do you do it without destroying anything, and how do you prove it?
**Asked in:** [CSS] scenario "you need to refactor a flat configuration into modules and switch from count to for_each"; [CSS] "What is a moved block and why does it matter for refactoring?"
**Key points:**
- `moved` blocks (1.1+) map old addresses to new ones, including index to key: `from = aws_subnet.s[0]`, `to = aws_subnet.s["eu-west-1a"]` (https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- The plan shows the moves; success is a plan with moves and no create or destroy (same page).
- Prove it in CI with `plan -detailed-exitcode` after applying (exit 0) or by checking `show -json` for no `delete` actions (https://developer.hashicorp.com/terraform/cli/commands/plan ; https://developer.hashicorp.com/terraform/internals/json-format).
- Keep the `moved` blocks; removing one later is a breaking change for anyone who has not applied it (https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- `terraform state mv` does the same out of band, with no plan review; for versions before 1.1 (https://developer.hashicorp.com/terraform/cli/commands/state/mv).
**Follow-up:** *Can you generate the 12 `moved` blocks?* Not with `for_each`: `moved` takes static addresses only (**[unverified]**: the refactoring page does not say so explicitly; test it).

#### I4. `tf-rename-into-module`: "Move resources into a module without downtime"
**Prompt:** You are extracting `aws_s3_bucket.assets` and its policy into `module.assets`. How do you avoid Terraform destroying and recreating the bucket?
**Asked in:** [DC] "How do you rename or move a resource without destroying it?"; [BA] "You would like to change the name of a resource but afraid to cause downtime. What can be done?"
**Key points:**
- `moved { from = aws_s3_bucket.assets  to = module.assets.aws_s3_bucket.this }` (https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- A module can only declare moves for its own objects and its children's; module renames use `from = module.a  to = module.b` (same page).
- Since 1.3, moves work across separate module packages (https://github.com/hashicorp/terraform/blob/v1.3/CHANGELOG.md).
- Cross-type moves only when the provider supports them (1.8); never from `resource` to `data` (https://github.com/hashicorp/terraform/blob/v1.8/CHANGELOG.md ; https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- Fallback: `terraform state mv aws_s3_bucket.assets module.assets.aws_s3_bucket.this`, `-dry-run` first (https://developer.hashicorp.com/terraform/cli/commands/state/mv).
**Follow-up:** *Why prefer the block over `state mv`?* It is reviewed in the plan, applied by CI like any change, and repeats for every environment that shares the code.

#### I5. `tf-import-clickops`: "Bring a hand-built AWS estate under Terraform"
**Prompt:** You join a team whose S3 buckets and IAM roles were made by hand. How do you bring them under Terraform without recreating them?
**Asked in:** [CSS] scenario "a team whose AWS estate was built by hand in the console"; [DC] "How does Terraform handle importing existing infrastructure, and what are the limitations?"; [BA] "Explain Terraform's import functionality"
**Key points:**
- `import` blocks (1.5+) make import part of plan: `import { to = aws_s3_bucket.logs  id = "corp-logs" }` (https://github.com/hashicorp/terraform/blob/v1.5/CHANGELOG.md ; https://developer.hashicorp.com/terraform/language/block/import).
- `terraform plan -generate-config-out=generated.tf` writes HCL for import blocks with no resource block; review and edit it (https://developer.hashicorp.com/terraform/cli/commands/plan).
- `for_each` on import blocks (1.7) imports many at once; `identity` instead of `id` (1.12) (https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md ; https://github.com/hashicorp/terraform/blob/v1.12/CHANGELOG.md).
- The goal is an import plan with no other changes; then the config matches reality.
- One object, one address: importing the same object twice causes trouble (https://developer.hashicorp.com/terraform/cli/commands/import).
- Bulk discovery: `terraform query` with `list` blocks (1.14) (https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md).
**Follow-up:** *Why is the import block better for CI than `terraform import`?* The command writes state immediately with no plan; the block is planned, reviewed and applied by the pipeline (https://developer.hashicorp.com/terraform/cli/commands/import).

#### I6. `tf-s3-backend`: "Configure an S3 backend today: DynamoDB or not?"
**Prompt:** You are setting up a new S3 backend in late 2026. Older blog posts all add a DynamoDB table. What do you configure, and why?
**Asked in:** [BA] "How do you configure an AWS S3 backend with DynamoDB state locking?"; [CSS] "What is state locking, and how does it work on S3 today?"
**Key points:**
- `use_lockfile = true` for S3-native locking; GA in 1.11, when the DynamoDB arguments were deprecated (https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md).
- DynamoDB locking "is deprecated and will be removed in a future minor version"; both may be set together only to migrate (https://developer.hashicorp.com/terraform/language/backend/s3).
- `encrypt = true` encrypts state and lock files server side; enable bucket versioning for recovery (same page).
- Partial configuration: keep credentials and per-environment values out of code with `-backend-config` (same page; https://developer.hashicorp.com/terraform/cli/commands/init).
- Endpoint overrides live in `endpoints { s3 = ... }` (since 1.6); `use_path_style` replaces `force_path_style` (https://github.com/hashicorp/terraform/blob/v1.6/CHANGELOG.md ; https://developer.hashicorp.com/terraform/language/backend/s3).
- Non-default workspaces live under `workspace_key_prefix` (default `env:`) (https://developer.hashicorp.com/terraform/language/backend/s3).
**Follow-up:** *Can you use a variable for the bucket name?* Backend blocks cannot use normal variables; use `-backend-config` ([BA] asks this; Terraform docs on partial configuration: https://developer.hashicorp.com/terraform/language/backend/s3). Note 1.15 allows variables in module `source`, not in backends (**[unverified]** for backends).

#### I7. `tf-migrate-backend`: "Move local state to S3 without losing anything"
**Prompt:** A project has grown up on local state. Walk through moving it to an S3 backend safely.
**Asked in:** [BA] "How do you migrate from local state to a new remote backend?"
**Key points:**
- Back up first: `terraform state pull > backup.tfstate` (https://developer.hashicorp.com/terraform/cli/commands/state/pull).
- Create the bucket (versioning on) outside this configuration; add the `backend "s3"` block (https://developer.hashicorp.com/terraform/language/backend/s3).
- `terraform init -migrate-state` copies the state; `-force-copy` answers yes in scripts (https://developer.hashicorp.com/terraform/cli/commands/init).
- `-reconfigure` is the opposite: it ignores the old backend and migrates nothing, a classic way to "lose" state (same page).
- Verify: `terraform plan -detailed-exitcode` exits 0 and `state list` matches the backup (https://developer.hashicorp.com/terraform/cli/commands/plan).
- Then delete the local `terraform.tfstate` so nobody uses it by mistake.
**Follow-up:** *What does `state push` refuse to do?* Push a state with a different lineage or a lower serial than the destination, unless `-force` (https://developer.hashicorp.com/terraform/cli/commands/state/push).

#### I8. `tf-environments`: "Workspaces or a directory per environment?"
**Prompt:** You manage dev, staging and prod for one service. A colleague wants one directory with three CLI workspaces. What do you recommend?
**Asked in:** [CSS] "How do you handle multiple environments?" and "Terraform CLI workspaces vs separate state: which do you prefer?"; [AV] "How Would You Structure Terraform for Multiple Environments?"; [BA] "Why workspaces might not be the best solution for managing states for different environments?"
**Key points:**
- Workspaces are separate states for one configuration and one backend (https://developer.hashicorp.com/terraform/language/state/workspaces).
- "Workspaces are not appropriate for system decomposition or deployments requiring separate credentials and access controls" (same page).
- HashiCorp recommends shared modules plus a separate root configuration per deployment, each holding only backend settings and a few `module` blocks (https://developer.hashicorp.com/terraform/cli/workspaces).
- Workspaces suit short-lived parallel copies, such as testing a feature branch (same page).
- With workspaces the current environment is invisible in the code (`terraform.workspace`), so applying to the wrong one is easy; `workspace show` in every pipeline step (https://developer.hashicorp.com/terraform/language/state/workspaces).
- Note the tension: the automation tutorial still suggests one backend with workspaces "where possible" (https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform).
**Follow-up:** *Can you delete a workspace that still tracks resources?* Only with `-force`, which leaves dangling resources Terraform can no longer manage (https://developer.hashicorp.com/terraform/cli/commands/workspace/delete).

#### I9. `tf-module-versioning`: "Roll out a breaking change to a shared module"
**Prompt:** Twenty teams use your internal VPC module. You need to rename a resource inside it and add a required variable. How do you design, version and release it?
**Asked in:** [CSS] "How do you structure a reusable module?", "How do you version modules and roll out a new version safely?", "Why should reusable modules not contain provider blocks?"; [BA] "How do you consume a versioned module from a VCS or the Terraform Registry?"
**Key points:**
- Consumers pin: registry modules with `version`, Git sources with `?ref=` to a tag or SHA (https://developer.hashicorp.com/terraform/language/modules/sources).
- Modules are not in the lock file, so without an exact pin every `init` may pick a newer version (https://developer.hashicorp.com/terraform/language/files/dependency-lock).
- Ship the rename with a `moved` block inside the module and keep it; removing it later breaks consumers who skipped a version (https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- Modules declare minimum provider versions (`>=`), not maximums, and leave provider configuration to the root (https://developer.hashicorp.com/terraform/language/providers/requirements).
- New required variable means a major version; add `validation` blocks and module `terraform test` runs to catch misuse (https://developer.hashicorp.com/terraform/language/expressions/custom-conditions ; https://developer.hashicorp.com/terraform/language/tests).
- 1.15 adds a `deprecated` attribute on variables and outputs, which warns callers before removal (https://github.com/hashicorp/terraform/blob/v1.15/CHANGELOG.md).
**Follow-up:** *What should consumers run after changing `source` or `version`?* `terraform init` (or `init -upgrade`) to fetch the new module ([BA] asks this; https://developer.hashicorp.com/terraform/cli/commands/init).

#### I10. `tf-lifecycle`: "Protect the database and replace the certificate with no outage"
**Prompt:** You manage a production database and a TLS certificate used by a load balancer. Which `lifecycle` settings would you use for each, and what are their limits?
**Asked in:** [DC] "What does the lifecycle block do?"; [CSS] "Explain the lifecycle meta-argument and its options."; [BA] "Is it possible to modify the default lifecycle? How? Why?"
**Key points:**
- `prevent_destroy = true` rejects plans that destroy the object, but "doesn't prevent Terraform from destroying a resource if you remove its configuration" (https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
- `create_before_destroy` builds the replacement first (certificate, launch template); it propagates to dependencies (same page).
- `ignore_changes` for attributes another system manages (an autoscaler's desired count) (same page).
- `replace_triggered_by` forces replacement when a referenced resource changes; plain values go through `terraform_data` (same page).
- `precondition` / `postcondition` (1.2+) assert assumptions, for example the AMI is the right architecture (https://developer.hashicorp.com/terraform/language/expressions/custom-conditions).
- `lifecycle { destroy = false }` on a resource (1.16) removes it from state instead of destroying (https://github.com/hashicorp/terraform/blob/v1.16/CHANGELOG.md ; https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
**Follow-up:** *`terraform test` cleanup hits `prevent_destroy`. What happens?* Since 1.14, test cleanup ignores `prevent_destroy` (https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md).

#### I11. `tf-removed-block`: "Hand a resource to another team without deleting it"
**Prompt:** The networking team will now own the shared Route 53 zone that your stack created. How do you stop managing it without deleting it?
**Asked in:** [CSS] "What does a removed block do?" and "When would you use terraform state mv, state rm and state pull/push?"
**Key points:**
- Delete the `resource` block and add `removed { from = aws_route53_zone.shared  lifecycle { destroy = false } }` (https://developer.hashicorp.com/terraform/language/block/removed).
- `destroy = false` forgets without destroying; the default `true` destroys (same page).
- `removed` blocks came in 1.7 as the plannable replacement for `terraform state rm`; the command remains for direct state edits (https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md).
- `state rm` docs recommend `removed` blocks: they can remove many resources and show up in normal plan review (https://developer.hashicorp.com/terraform/cli/commands/state/rm).
- The other team then adopts it with an `import` block (https://developer.hashicorp.com/terraform/language/block/import).
- Since 1.9 `removed` blocks can run destroy-time provisioners (https://github.com/hashicorp/terraform/blob/v1.9/CHANGELOG.md).
**Follow-up:** *What happens if you just delete the resource block?* The next plan destroys the real zone; that is the default for a resource missing from configuration (same `removed` page, `destroy` default).

#### I12. `tf-testing-modules`: "How do you test a module before teams use it?"
**Prompt:** You maintain a module that builds S3 buckets with naming rules and encryption. How would you test it, fast in CI and without a cloud account?
**Asked in:** [CSS] "How do you test Terraform code with terraform test?"; [BA] "How do you test a Terraform module?"
**Key points:**
- `terraform test` (GA 1.6) runs `.tftest.hcl` files with `run` blocks and `assert { condition, error_message }` (https://developer.hashicorp.com/terraform/language/tests ; https://github.com/hashicorp/terraform/blob/v1.6/CHANGELOG.md).
- `command = plan` makes a run unit-test-like; the default `apply` creates real resources and destroys them at the end of the file, in reverse run order (https://developer.hashicorp.com/terraform/language/tests).
- `expect_failures` tests that a variable validation or condition fails on bad input (same page).
- `mock_provider` and `override_resource` (1.7) let apply-mode tests run with no credentials (https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md).
- CI flags: `-junit-xml` (GA 1.11), `-json`, `-filter`, default `tests/` directory (https://developer.hashicorp.com/terraform/cli/commands/test).
- Static checks still come first: `fmt -check`, `validate`, tflint (see B6).
**Follow-up:** *What is a gap of `command = plan` tests?* Computed attributes are unknown at plan, so assertions on them need apply or `override_during = plan` (1.11) (https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md).

### Senior

#### S1. `tf-stale-lock`: "`Error acquiring the state lock` after a CI runner died"
**Prompt:** A CI runner was killed mid-apply. Every run now fails with "Error acquiring the state lock". What do you check before touching the lock, and how do you clear it?
**Asked in:** [CSS] scenario "an apply fails with Error acquiring the state lock. What do you do?"; [AV] "Terraform State Is Locked. How Would You Troubleshoot It?"; [DH-lock]; [RG] (state lock resolution topic)
**Key points:**
- The error prints the lock info, including the lock ID; Terraform needs that ID as a nonce for `force-unlock` (https://developer.hashicorp.com/terraform/language/state/locking).
- Prove the holder is dead (no running job, no process) before unlocking; unlocking someone else's live lock can cause multiple writers and corruption (same page).
- `terraform force-unlock LOCK_ID` releases it and does not change infrastructure (https://developer.hashicorp.com/terraform/cli/commands/force-unlock).
- A killed apply may have left real changes not yet in state: back up with `state pull`, then `plan` and reconcile (orphans need `import`) (https://developer.hashicorp.com/terraform/cli/commands/state/pull ; https://developer.hashicorp.com/terraform/language/import).
- With S3 native locking the lock is the `<key>.tflock` object; with legacy DynamoDB it is a table item (https://developer.hashicorp.com/terraform/language/backend/s3).
- Fix the cause: pipeline concurrency limits per state, `-lock-timeout` so queued jobs wait (https://developer.hashicorp.com/terraform/cli/commands/plan).
**Follow-up:** *Why not just add `-lock=false` to get unblocked?* It skips locking for that run, so a second writer can corrupt state; the docs call it dangerous (https://developer.hashicorp.com/terraform/cli/commands/plan).

#### S2. `tf-state-corruption`: "The remote state is corrupted or was overwritten"
**Prompt:** After a botched manual `state push`, the plan wants to recreate half of production. How do you recover, and what stops this happening again?
**Asked in:** [AV] "What Happens If Terraform State Is Lost?"; [CSS] "When would you use terraform state mv, state rm and state pull/push?"; [DH-409]
**Key points:**
- Stop all applies first (pause pipelines); do not "fix" by applying.
- Restore a known-good version: S3 bucket versioning is the recommended recovery path (https://developer.hashicorp.com/terraform/language/backend/s3).
- `state push` normally refuses a different lineage or a lower serial than the remote, which is what protects against overwrites; `-force` disables both checks (https://developer.hashicorp.com/terraform/cli/commands/state/push).
- Inspect with `state pull` (raw JSON, upgraded to the current format) and `state list` before pushing anything back (https://developer.hashicorp.com/terraform/cli/commands/state/pull ; https://developer.hashicorp.com/terraform/cli/commands/state/list).
- Never hand-edit state JSON; use `terraform state` subcommands or `moved`/`removed`/`import` blocks (https://developer.hashicorp.com/terraform/language/state).
- Validate with `plan -detailed-exitcode` (exit 0 means state and reality agree with code) (https://developer.hashicorp.com/terraform/cli/commands/plan).
- Restrict who can write state (IAM on the bucket) and remove manual `push` from runbooks.
**Follow-up:** *What are lineage and serial?* Lineage identifies one state's history; serial increments on every write. A differing lineage "suggests that the states are completely different" (https://developer.hashicorp.com/terraform/cli/commands/state/push).

#### S3. `tf-partial-apply`: "Apply failed halfway through"
**Prompt:** An apply created a VPC and subnets, then failed on the NAT gateway with a quota error. What state are you in, and what do you do?
**Asked in:** [AV] "Terraform Apply Failed Halfway Through. What Would You Do?"; [CSS] scenario "an apply fails halfway through, after some resources were created"; [RG] (partially failed apply topic)
**Key points:**
- Terraform is not transactional: what succeeded is recorded in state and stays; a failing postcondition "does not undo any actions Terraform has already taken" (https://developer.hashicorp.com/terraform/language/expressions/custom-conditions).
- Do not destroy and start again; fix the cause (quota, permissions) and re-run `plan`, which shows only the remainder.
- Resources created but not recorded (crash) show up as name clashes; adopt them with `import` (https://developer.hashicorp.com/terraform/language/import).
- An object left half-created is marked tainted and planned for replacement; `-replace` forces that deliberately (https://developer.hashicorp.com/terraform/cli/commands/taint).
- A saved plan from before the failure is now stale and cannot be applied (https://github.com/hashicorp/terraform/issues/21785 ; doc request https://github.com/hashicorp/web-unified-docs/issues/2827).
**Follow-up:** *How do you shrink this risk?* Smaller states per component (S9), preconditions for quotas and inputs, and `-parallelism` tuned for rate-limited APIs (https://developer.hashicorp.com/terraform/cli/commands/plan).

#### S4. `tf-secrets-in-state`: "Security found plain-text DB passwords in state"
**Prompt:** A security review finds the RDS master password in plain text in your state files and in CI plan artifacts. What do you do now and long term?
**Asked in:** [CSS] scenario "a security review finds plain-text database passwords in your state files"; [DC] "How do you handle secrets management in Terraform, and what are the best practices?"; [AV] "How Do You Secure Terraform Secrets?"; [BA] "How can you manage secrets/credentials in CI/CD?"
**Key points:**
- Treat it as an incident: rotate the password, then restrict and audit who can read the state bucket and CI artifacts (state can contain secrets: https://developer.hashicorp.com/terraform/language/state).
- `sensitive` only redacts output; state and plan files still hold the value (https://developer.hashicorp.com/terraform/language/state/sensitive-data).
- Saved plan files contain sensitive values in clear text; protect or encrypt plan artifacts (https://developer.hashicorp.com/terraform/cli/commands/plan ; https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform).
- Keep secrets out of state: `ephemeral` resources and variables (1.10) are never stored in plan or state; write-only `_wo` arguments (1.11) pass values to resources without persisting them (https://developer.hashicorp.com/terraform/language/state/sensitive-data ; https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md).
- Or let the service own the secret (for example a managed master password in Secrets Manager) so Terraform never sees it (**[unverified]**: AWS provider argument names not checked).
- Encrypt state at rest (`encrypt = true` on S3); OpenTofu adds client-side state and plan encryption (https://developer.hashicorp.com/terraform/language/backend/s3 ; https://opentofu.org/docs/language/state/encryption/).
**Follow-up:** *Does `terraform output -json` hide it?* No, `-json` and `-raw` print sensitive values in plain text; only `ephemeral` outputs are omitted (https://developer.hashicorp.com/terraform/cli/commands/output).

#### S5. `tf-ci-pipeline`: "Design the Terraform pipeline with approvals"
**Prompt:** Design a CI/CD pipeline for a Terraform root module: what runs on a pull request, what runs on merge, and how do you make sure what was approved is what gets applied?
**Asked in:** [AV] "How Would You Design a CI/CD Pipeline for Terraform With Approvals?"; [CSS] "Design a CI/CD pipeline for Terraform. What does a good plan review look like?"; [DC] "How do you integrate Terraform into a CI/CD pipeline?"
**Key points:**
- PR stage: `fmt -check -recursive`, `init -lockfile=readonly`, `validate`, tests, then `plan -input=false -out=tfplan` (https://developer.hashicorp.com/terraform/cli/commands/fmt ; https://developer.hashicorp.com/terraform/cli/commands/init ; https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform).
- `-detailed-exitcode` tells the pipeline whether there are changes (0 none, 1 error, 2 changes) (https://developer.hashicorp.com/terraform/cli/commands/plan).
- Publish `terraform show -json tfplan` for policy checks and a human-readable plan for the reviewer (https://developer.hashicorp.com/terraform/cli/commands/show).
- Apply the saved plan file after approval: `terraform apply tfplan` runs it with no prompt and allows no new planning options (https://developer.hashicorp.com/terraform/cli/commands/apply).
- The plan artifact holds config, state and variables (secrets) and must be restored at the same absolute path with its `.terraform` directory (https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform).
- `TF_IN_AUTOMATION` and `-input=false` for non-interactive runs; one job at a time per state, `-lock-timeout` to queue (same tutorial; https://developer.hashicorp.com/terraform/cli/commands/plan).
**Follow-up:** *Why not `apply -auto-approve` on merge?* It re-plans, so it can apply something nobody reviewed, including deletes (https://developer.hashicorp.com/terraform/cli/commands/apply).

#### S6. `tf-stale-plan`: "Approved plan, but another merge changed state first"
**Prompt:** A plan was approved on Monday. On Tuesday another PR merged and applied to the same state. Your pipeline now applies Monday's plan file. What happens, and how do you design for it?
**Asked in:** [CSS] scenario "a reviewed plan was approved, but by the time it applied, another merge had changed the same state"
**Key points:**
- Terraform compares the state serial and lineage recorded in the plan with the current state and refuses with "Saved plan is stale" if they differ (https://github.com/hashicorp/terraform/issues/21785 ; https://github.com/hashicorp/web-unified-docs/issues/2827).
- That refusal is the safety net; the fix is to re-plan and re-approve, never to bypass.
- Serialise applies per state (one pipeline lane, locking) so plans are applied in order (https://developer.hashicorp.com/terraform/language/state/locking).
- Even no-op writes can bump the serial and invalidate plans (bug report: https://github.com/hashicorp/terraform/issues/39330).
- Keep the window short: plan just before apply, or re-plan automatically after each merge.
**Follow-up:** *How does a merge queue help?* It tests and applies one change at a time against the latest main, so the reviewed plan is the one applied (design point, **[unverified]** as a Terraform doc statement).

#### S7. `tf-policy-as-code`: "Stop public buckets and unapproved deletes before apply"
**Prompt:** Security wants no public S3 buckets, mandatory tags and no deletes of databases without a second approver. Where do you enforce this: variable validation, preconditions, `check` blocks, Sentinel, OPA or Terraform Policy?
**Asked in:** [CSS] "What is policy as code, and how do Sentinel and OPA compare?" and "How do variable validation, preconditions, postconditions and check blocks differ?"
**Key points:**
- Variable `validation` (0.13) runs before planning and blocks; `precondition`/`postcondition` (1.2) block the resource; `check` blocks (1.5) only warn (https://developer.hashicorp.com/terraform/language/expressions/custom-conditions).
- In-module conditions are written by module authors and can be edited by the same team, so they guard correctness, not organisation policy.
- Organisation policy runs on the plan from outside: HCP Terraform supports Terraform policy, Sentinel and OPA policy sets evaluated on each run (https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement).
- Without HCP: evaluate `terraform show -json tfplan` with OPA/conftest, for example deny any `resource_changes` with `"delete"` on `aws_db_instance` (https://developer.hashicorp.com/terraform/internals/json-format ; OPA tooling itself **[unverified]**, not fetched).
- Terraform 1.17 made Terraform Policy GA in the CLI with `-policies` on plan, apply and query (https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md).
- `prevent_destroy` is a last line, but it is bypassed by deleting the block (https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
**Follow-up:** *When is a `check` block the right tool?* For post-apply health assertions, such as an endpoint answering, where a failure should warn but not fail the run (https://developer.hashicorp.com/terraform/language/block/check).

#### S8. `tf-provider-upgrade`: "After a major provider upgrade the plan changes dozens of resources"
**Prompt:** You bump the AWS provider from 5.x to 6.x and the plan wants to change or replace dozens of resources. How do you handle the upgrade?
**Asked in:** [CSS] scenario "after a major provider upgrade, the plan wants to change dozens of resources"; [CSS] "How do you manage Terraform and provider versions across many repositories?"; [DH-hash]
**Key points:**
- Upgrade deliberately on a branch: change the root `~>` constraint, `terraform init -upgrade`, review the `.terraform.lock.hcl` diff (https://developer.hashicorp.com/terraform/language/providers/requirements ; https://developer.hashicorp.com/terraform/language/files/dependency-lock).
- Read the provider's upgrade guide for renamed or removed arguments (**[unverified]**: AWS provider v6 guide not fetched).
- Treat every replace in the plan as a bug to explain; use `moved` (cross-type when the provider supports it, 1.8) or argument changes, not blind applies (https://github.com/hashicorp/terraform/blob/v1.8/CHANGELOG.md).
- Apply environment by environment; dev first.
- Re-lock for every platform the team uses with `providers lock -platform=...` to avoid checksum errors (https://developer.hashicorp.com/terraform/cli/commands/providers/lock).
- CI uses `init -lockfile=readonly` so nobody upgrades by accident (https://developer.hashicorp.com/terraform/cli/commands/init).
**Follow-up:** *A teammate deletes the lock file to fix a checksum error. Problem?* It throws away the reviewed versions and hashes; a maintainer notes the lock file exists to prevent exactly that ([DH-hash]); re-run `providers lock` instead.

#### S9. `tf-split-state`: "Plans take 20 minutes and hit API rate limits"
**Prompt:** One root module manages 3,000 resources for networking, data and apps. Plans take 20 minutes, hit rate limits and every change is high risk. What do you do?
**Asked in:** [CSS] "How do you decide how to split state, and what is blast radius?" and scenario "plans on your main configuration have become very slow and often hit API rate limits"
**Key points:**
- Split along architectural boundaries into separate configurations, each with its own backend (https://developer.hashicorp.com/terraform/cli/workspaces).
- Share data between them with outputs read via `terraform_remote_state` or, better, data sources (**[unverified]**: page on remote state data source not fetched).
- Move resources between states without recreating: `removed { lifecycle { destroy = false } }` in the old one, `import` in the new one (https://developer.hashicorp.com/terraform/language/block/removed ; https://developer.hashicorp.com/terraform/language/block/import).
- Short-term relief: `-parallelism=n` (default 10), `-refresh=false` when safe, and the 1.17 `-minimal-refresh` (https://developer.hashicorp.com/terraform/cli/commands/plan ; https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md).
- `-target` is for exceptional recovery, not a routine way to speed up (https://developer.hashicorp.com/terraform/cli/commands/plan).
**Follow-up:** *What is the cost of splitting?* Cross-state dependencies and ordering across pipelines; outputs become an interface you must version.

#### S10. `tf-prod-db-destroyed`: "A pipeline destroyed the production database"
**Prompt:** A refactor PR renamed a resource; the pipeline auto-applied and destroyed the production database. Walk through the response and the guardrails you add.
**Asked in:** [CSS] scenario "a pipeline destroyed a production database by accident. Walk through your response."; [DC] "Someone deleted a production resource in the cloud console. How do you recover?"
**Key points:**
- Stop the pipeline, restore from backups or snapshots, then reconcile state with `import` for the restored instance (https://developer.hashicorp.com/terraform/language/import).
- Root cause: a rename without a `moved` block is planned as destroy plus create (https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- Guardrail 1: `prevent_destroy = true` on stateful resources (and know it is bypassed when the block is deleted) (https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
- Guardrail 2: block any plan containing `delete` on protected types by inspecting `show -json` output, with a second approver to override (https://developer.hashicorp.com/terraform/cli/commands/show ; https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement).
- Guardrail 3: apply only reviewed saved plans; no `-auto-approve` re-plans (https://developer.hashicorp.com/terraform/cli/commands/apply).
- Provider-side protection such as deletion protection on the database (**[unverified]**: AWS provider argument not checked).
**Follow-up:** *Which Terraform feature would have made the rename safe?* A `moved` block; the plan would show a move and no destroy.

#### S11. `tf-opentofu`: "Should we move to OpenTofu?"
**Prompt:** Your company asks you to evaluate moving from Terraform to OpenTofu. What differs that matters, and how do you run the evaluation?
**Asked in:** [CSS] "What changed with Terraform's licence, and what is OpenTofu?", "OpenTofu vs Terraform: how would you choose for a new project?", scenario "your company wants to evaluate moving from Terraform to OpenTofu"; [DC] "What is OpenTofu, and how does it relate to Terraform?"
**Key points:**
- Terraform 1.6.0 and later is under the Business Source License 1.1 (Change License MPL 2.0 after four years; licensor IBM) (https://github.com/hashicorp/terraform/blob/main/LICENSE).
- OpenTofu-only features: client-side state and plan encryption (1.7) (https://opentofu.org/docs/language/state/encryption/), `-exclude` (1.9) (https://opentofu.org/docs/v1.9/cli/commands/plan/), provider `for_each` (1.9) (https://opentofu.org/blog/opentofu-1-9-0/).
- Shared since the fork in both: `removed` blocks and `for_each` imports (both 1.7) (https://opentofu.org/docs/v1.7/intro/whats-new/ ; https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md).
- Terraform-only since the fork: ephemeral and write-only (1.10, 1.11), `terraform query` and actions (1.14), Terraform Policy (1.17), HCP integration (https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md ; https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md). Whether OpenTofu has equivalents: **[unverified]**, check its current release notes.
- Evaluate on a copy: same code, `plan` with both tools must show no changes; check provider and registry availability and the state format compatibility for your versions (**[unverified]** per version).
**Follow-up:** *Can you switch back after enabling OpenTofu state encryption?* Only by migrating to the `unencrypted` method with a fallback first (https://opentofu.org/docs/language/state/encryption/).

## Part 3: Lab ideas

### 3.0 Shared harness on real AWS (applies to every Lab below)

**Sandbox constraints from the spec** (`.scratch/devops-trainer-mvp/spec.md`): one `docker:dind` sandbox per Attempt under Sysbox, 1 GB memory, 1 CPU, on `labnet`; setup timeout 120 s default, check timeout 180 s; files move only as tar streams; the Lab folder has no sandbox-image field; opening another Lab destroys the sandbox while the Attempt stays Active; Reset rebuilds the sandbox and reruns setup in the same Attempt.

**What changes with real AWS**
1. **Internet is required.** Every Lab calls AWS APIs, and `terraform init` downloads providers from the registry. The spec's "Everything works offline once the image mirror is warm" does not hold for this Track; the app should say so before a Terraform Attempt starts and fail setup clearly when AWS is unreachable.
2. **Tools in the sandbox:** `terraform` 1.17.3, AWS CLI v2 and `jq`. `docker:dind` is Alpine and has none of them. Options: a Track-level sandbox image (a spec change, since sandbox options are fixed in code), or the `hashicorp/terraform:1.17.3` image (on this host, 158 MB) as a nested container. **[unverified]** which is simpler under Sysbox.
3. **Provider download time:** a cold `init` of the AWS provider took 87 s and 794 MB (linter research). With internet that works, but it eats the 120 s setup budget. Keep a shared plugin cache: `TF_PLUGIN_CACHE_DIR` on a read-only volume pre-filled with the pinned versions; by default Terraform uses a cached package only if it matches a lock-file checksum (https://developer.hashicorp.com/terraform/cli/config/config-file). Ship each Lab's `.terraform.lock.hcl` in `files/`. The spec forbids writable host bind mounts, not read-only volumes.
4. **Credentials:** short-lived STS credentials for the Lab role, injected by the backend as `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`, `AWS_REGION` into every exec (terminal, setup, check, teardown); never in files (Part 4.1). The terminal shows them in `env`, which is acceptable for the Learner's own short-lived session.
5. **Per-Attempt identity:** the backend also sets `TF_VAR_attempt=<attempt id>`, `TF_AWS_DEFAULT_TAGS_Track=terraform` and `TF_AWS_DEFAULT_TAGS_AttemptId=<attempt id>`, so every provider-created resource is tagged without tag code in Lab files (env-var default tags: https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/index.html.markdown). `setup.sh` writes `suffix = "<attempt>-<4 random hex>"` into `terraform.auto.tfvars`, so a Reset never reuses a name (SQS refuses a same-name queue for 60 s after a delete: https://docs.aws.amazon.com/AWSSimpleQueueService/latest/APIReference/API_DeleteQueue.html). Anything `setup.sh` creates with the AWS CLI passes the same two tags.
6. **State must outlive the sandbox.** Local state in `/lab` is lost when the sandbox is destroyed (another Lab opened, Reset), which would orphan real resources. So every Lab except L7 ships a `backend.tf` (not an editor file) for the per-Learner state bucket, and `setup.sh` runs `terraform init -backend-config=key=attempts/$ATTEMPT_ID/terraform.tfstate` (Part 4.6). L7 starts on local state on purpose and relies on the sweep below.
7. **Setup is re-run** on Reset and on return to an Active Attempt, so it must be idempotent: run `teardown.sh` first on Reset, and skip creating what already exists on return **[unverified]** against the exact lifecycle code.
8. **Cleanup contract (new, a spec change):** a `teardown.sh` in each Lab folder, run by the backend when an Attempt is Passed, Given up, Reset, or abandoned (sandbox destroyed with the Attempt never resumed after N days). Default body: `terraform destroy -auto-approve -input=false` in each root, then delete the Attempt's state keys. A global sweeper deletes anything still tagged with that `AttemptId` via the Resource Groups Tagging API (Part 4.4). Self-test gains a step: after the Solution passes, run teardown, then `GetResources` for that `AttemptId` must return nothing.
9. **Eventual consistency and latency:** checks retry reads for up to about 15 s after an apply, like the Docker checks' `seq 15` loops (IAM and other services are eventually consistent: https://docs.aws.amazon.com/IAM/latest/UserGuide/troubleshoot_general.html). No Lab creates IAM resources, which avoids the slowest propagation. Real `plan`/`apply` times were not measured: **[unverified]**; measure during self-test before setting `checkTimeoutSeconds`.
10. **Cost:** every Lab below stays within Always Free limits when it uses only S3, SQS, SSM standard parameters, SNS and DynamoDB with provisioned 1/1 capacity (Part 4.3). Per-Lab cost notes are inline. No Lab uses a KMS customer managed key, Secrets Manager, EC2, NAT or RDS.

**Provider block shared by all Labs** (`files/provider.tf`):

```hcl
variable "attempt" { type = string }            # from TF_VAR_attempt
variable "suffix"  { type = string }            # from terraform.auto.tfvars, written by setup.sh
variable "region"  { default = "us-east-1" }    # the Track region allowed by the guardrail
data "aws_caller_identity" "me" {}
locals {
  # account regional namespace: only this account can ever own these names (Part 4.5)
  bucket_tail = "${var.suffix}-${data.aws_caller_identity.me.account_id}-${var.region}-an"
}
provider "aws" {
  region              = var.region
  allowed_account_ids = ["111122223333"]        # the sandbox account, filled in at install
  # credentials and default tags come from the environment (Part 4.1, 4.4)
}
```

Buckets in Labs then use `bucket = "tftrack-<name>-${local.bucket_tail}"` with `bucket_namespace = "account-regional"` (https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/r/s3_bucket.html.markdown), staying under 63 characters; the guardrail allows only `tftrack-*` buckets. Whether the pinned provider version has `bucket_namespace`: **[unverified]**; fall back to `bucket_prefix = "tftrack-<name>-"`.

**check.sh helpers** (same `r()` shape as `tracks/docker/labs/docker-fix-crash/check.sh`; every run prints the same ids):

```sh
#!/bin/sh
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
export TF_IN_AUTOMATION=1 TF_INPUT=0
aws() { command aws --region "$AWS_REGION" "$@"; }                 # credentials from the env
retry() { for _ in $(seq 15); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }  # eventual consistency
tf_plan_code() { terraform plan -detailed-exitcode -lock=false -out=/tmp/check.tfplan >/tmp/plan.log 2>&1; echo $?; }  # 0 none, 1 error, 2 changes
plan_json() { terraform show -json /tmp/check.tfplan; }
addr_attr() { terraform show -json | jq -r --arg a "$1" --arg k "$2" '.values.root_module.resources[] | select(.address==$a) | .values[$k]'; }
```

Grading primitives, each with its source:
- `terraform plan -detailed-exitcode`: 0 no changes, 1 error, 2 changes (https://developer.hashicorp.com/terraform/cli/commands/plan).
- `terraform show -json PLAN`: every deletion has `"delete"` in `change.actions`; `previous_address` marks a `moved` instance; `change.importing` marks an import; state JSON is under `values.root_module.resources` (https://developer.hashicorp.com/terraform/internals/json-format).
- `terraform state list`, `terraform state show -json ADDR` (1.16+), `terraform state pull` (https://developer.hashicorp.com/terraform/cli/commands/state/list ; https://github.com/hashicorp/terraform/blob/v1.16/CHANGELOG.md ; https://developer.hashicorp.com/terraform/cli/commands/state/pull).
- `terraform validate -json`, `terraform fmt -check -recursive` (https://developer.hashicorp.com/terraform/cli/commands/validate ; https://developer.hashicorp.com/terraform/cli/commands/fmt).
- AWS CLI against the real account for the real side: `s3api head-bucket`, `get-bucket-versioning`, `get-bucket-tagging`, `sqs get-queue-url`, `sqs get-queue-attributes`, `sqs list-queue-tags`, `ssm get-parameter`, `dynamodb describe-table`.
- A check never applies on the Learner's behalf, and uses `-lock=false` only where locking is not under test.

Suggested `track.yaml` order: `tf-first-bucket`, `tf-fix-validate`, `tf-provider-pinning`, `tf-import-bucket`, `tf-count-to-for-each`, `tf-drift`, `tf-remote-backend`, `tf-removed-handoff`, `tf-lifecycle-protect`, `tf-stale-lock`, `tf-secret-leak`, `tf-write-a-test` (12 Labs: 3 Beginner, 4 Intermediate, 5 Senior).

### Beginner

#### L1. `tf-first-bucket`: Create a versioned, tagged bucket (lab)
- **Scenario:** `/lab` has `provider.tf`, `backend.tf` and an empty `main.tf`. Create bucket `tftrack-assets-${local.bucket_tail}` with versioning enabled and tag `owner = "learner"`, apply it, and leave a clean plan.
- **Starting files:** `provider.tf`, `backend.tf`, `versions.tf` (`required_providers aws ~> X.Y`), `.terraform.lock.hcl`, empty `main.tf`. `editorFiles: [main.tf]`.
- **setup.sh:** write `terraform.auto.tfvars`; `terraform init -backend-config=key=...`.
- **Passing:** state holds the bucket and its versioning resource, AWS agrees, nothing left to change.
- **check.sh assertions:**
  1. `in-state`: a resource of `type == "aws_s3_bucket"` in `terraform show -json | jq '.values.root_module.resources'`; read its `bucket` value into `$B`.
  2. `exists`: `retry aws s3api head-bucket --bucket "$B"`.
  3. `versioning`: `aws s3api get-bucket-versioning --bucket "$B" --query Status --output text` is `Enabled` (versioning belongs in `aws_s3_bucket_versioning`; the inline block is deprecated: https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/r/s3_bucket.html.markdown).
  4. `tag`: `get-bucket-tagging` has `owner=learner` (and the default `AttemptId` tag, proving tags flow from the env).
  5. `clean-plan`: `tf_plan_code` is 0.
- **Cleanup:** `teardown.sh` destroys; versioned buckets with objects need `force_destroy = true` (same provider page), so the Lab says to add it, and the sweep is the fallback.
- **Cost:** free (one empty bucket; S3 free amounts **[unverified]**, usage is a handful of requests).
- **Interview link:** B1, B5.

#### L2. `tf-fix-validate`: Make the configuration validate (break-and-fix)
- **Scenario:** a colleague's `main.tf` fails in CI. Fix it so `fmt`, `validate` and `plan` pass, without changing what it builds (an SQS queue and a DynamoDB table with `PROVISIONED` 1/1 capacity).
- **Starting files:** `main.tf` with: a misspelled reference `var.nme`; `read_capacity = "five"`; `for_each` over a list (needs `toset()`: https://developer.hashicorp.com/terraform/language/meta-arguments/for_each); bad indentation; `variables.tf`. `editorFiles: [main.tf, variables.tf]`.
- **setup.sh:** write tfvars; `terraform init` (succeeds; the errors show at validate).
- **Passing:** formatted, valid, and the plan would create exactly the queue and the table. Nothing is applied.
- **check.sh assertions:**
  1. `fmt`: `terraform fmt -check -recursive` exits 0.
  2. `valid`: `terraform validate -json | jq -e .valid`; on failure report the first diagnostic's `summary` and `range.start.line` as `message` and `line`, with `file` from `range.filename`.
  3. `plans`: `tf_plan_code` is 2 (changes pending, not an error; the plan calls AWS, so credentials are tested too).
  4. `same-intent`: `plan_json | jq '[.resource_changes[] | select(.change.actions==["create"]) | .type] | sort'` equals the expected list.
  5. `capacity`: the table's planned `billing_mode` is `PROVISIONED` with 1/1 (keeps it in the free 25 RCU/WCU: https://aws.amazon.com/dynamodb/pricing/on-demand/).
- **Cleanup:** nothing is created; `teardown.sh` still runs destroy in case the Learner applied.
- **Cost:** free (plan only).
- **Interview link:** B6.

#### L3. `tf-provider-pinning`: Pin the provider and lock it for two platforms (lab)
- **Scenario:** the repo has `version = ">= 3.0"` for `hashicorp/random` and no lock file; CI picked a new major last week. Pin it as the docs recommend for a root module and commit a lock file valid for `linux_amd64` and `darwin_arm64`.
- **Why `random`, not `aws`:** no cloud calls, small downloads. With internet available, `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` fetches official checksums from the registry (https://developer.hashicorp.com/terraform/cli/commands/providers/lock).
- **Starting files:** `versions.tf`, `main.tf` with one `random_pet`. No `backend.tf` (no real resources).
- **Passing:** constraint `~> 3.6`, lock file records a 3.6.x version with hashes for both platforms, `init -lockfile=readonly` succeeds.
- **check.sh assertions:**
  1. `constraint`: `grep -E 'version *= *"~> *3\.6"' versions.tf` (https://developer.hashicorp.com/terraform/language/providers/requirements).
  2. `lockfile`: `.terraform.lock.hcl` has `provider "registry.terraform.io/hashicorp/random"` with `version = "3.6.` (https://developer.hashicorp.com/terraform/language/files/dependency-lock).
  3. `platforms`: at least two `h1:` hashes. How many `h1:` entries `providers lock` writes per platform: **[unverified]**, fix the threshold in self-test.
  4. `readonly-init`: in a temp copy, `rm -rf .terraform && terraform init -lockfile=readonly -input=false` exits 0 (https://developer.hashicorp.com/terraform/cli/commands/init).
- **Cleanup:** none (no AWS resources). **Cost:** free.
- **Interview link:** B3, B8, S8.

### Intermediate

#### L4. `tf-import-bucket`: Adopt a bucket made with the AWS CLI (lab)
- **Scenario:** someone created `tftrack-legacy-<tail>` by hand with versioning and two tags. Bring it under Terraform with an `import` block, with no changes to the real bucket.
- **Starting files:** `provider.tf`, `backend.tf`, empty `import.tf` and `main.tf`; `lab.md` prints the bucket name. `editorFiles: [import.tf, main.tf]`.
- **setup.sh:** `aws s3api create-bucket --bucket tftrack-legacy-<tail> --bucket-namespace account-regional` (https://docs.aws.amazon.com/AmazonS3/latest/userguide/bucketnamingrules.html), `put-bucket-versioning Status=Enabled`, `put-bucket-tagging` with `team=finance`, `env=prod`, `Track=terraform`, `AttemptId=<id>` (so the sweep finds it), and upload `marker.txt`.
- **Hints:** `import { to = aws_s3_bucket.reports  id = "<name>" }`; `terraform plan -generate-config-out=generated.tf` (https://developer.hashicorp.com/terraform/cli/commands/plan); review, apply. The generated config will want the default tags added to the bucket; that is an update, not a replace.
- **Passing:** the bucket is in state, the plan after apply is empty, the bucket was not recreated, the business tags are unchanged.
- **check.sh assertions:**
  1. `import-block`: `grep -q '^import *{' *.tf`.
  2. `in-state`: `terraform state list | grep -q '^aws_s3_bucket\.'` and its `bucket` value is the legacy name.
  3. `not-recreated`: `aws s3api head-object --bucket "$B" --key marker.txt` exits 0.
  4. `tags-kept`: `get-bucket-tagging` still has `team=finance` and `env=prod`.
  5. `clean-plan`: `tf_plan_code` is 0.
- **Cleanup:** destroy fails on a non-empty bucket unless the Learner added `force_destroy = true`; `teardown.sh` falls back to `aws s3 rb --force` for buckets tagged with the `AttemptId`.
- **Cost:** free.
- **Variant (senior):** three buckets, one `import` block with `for_each` (1.7: https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md).
- **Interview link:** I5.

#### L5. `tf-count-to-for-each`: Refactor with zero destroys (lab)
- **Scenario:** `aws_sqs_queue.q` uses `count` over `["orders","payments","refunds"]` (names `tftrack-<name>-${var.suffix}`); setup applied it. Convert to `for_each` keyed by name and remove `"payments"`, so only the payments queue is destroyed and the other two keep their URLs.
- **Starting files:** `main.tf` with the `count` version, `provider.tf`, `backend.tf`. `editorFiles: [main.tf]`.
- **setup.sh:** tfvars, init, `terraform apply -auto-approve`, then save each queue's `CreatedTimestamp` (`aws sqs get-queue-attributes --attribute-names CreatedTimestamp`) to `/var/lab/created`. A queue recreated with the same name gets the same URL, so the URL alone cannot prove survival; the creation time can. (Tagging the queue outside Terraform would not work: the provider manages the full tag set, so a clean plan would want to remove it: **[unverified]** as a quoted provider statement.)
- **Hints:** a `moved` block per kept instance (`from = aws_sqs_queue.q[0]` `to = aws_sqs_queue.q["orders"]`) (https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- **Passing:** state has `q["orders"]` and `q["refunds"]`, the original queues survive, payments is gone, nothing left to plan.
- **check.sh assertions:**
  1. `for-each`: `terraform state list` has `aws_sqs_queue.q["orders"]` and `aws_sqs_queue.q["refunds"]`, no `aws_sqs_queue.q[0]`.
  2. `same-queues`: `CreatedTimestamp` for orders and refunds equals the values in `/var/lab/created`.
  3. `payments-gone`: `get-queue-url` for payments fails. SQS deletion "takes up to 60 seconds" and the queue may still answer meanwhile (https://docs.aws.amazon.com/AWSSimpleQueueService/latest/APIReference/API_DeleteQueue.html), so judge this from state and the plan, not only from the API: pass if the queue is absent **or** the payments address is absent from state.
  4. `moved-kept`: `grep -c '^moved' *.tf` is at least 2.
  5. `clean-plan`: `tf_plan_code` is 0.
- **Variant (module extraction):** move a bucket into `module.assets` with `moved`; same checks (interview I4).
- **Cleanup:** destroy. **Cost:** free (SQS: 1 million requests a month free: https://aws.amazon.com/sqs/pricing/).
- **Interview link:** B4, I3, I4.

#### L6. `tf-drift`: Detect and reconcile drift (break-and-fix)
- **Scenario:** during an incident someone changed things by hand. Bucket `tftrack-logs-<tail>` lost its `retention` tag and gained `debug=true`; queue `tftrack-jobs-<suffix>` had its `message_retention_seconds` raised from 4 days to 14 days. Team decision (in `lab.md`): keep the retention change, revert the tags.
- **Why not DynamoDB billing mode:** switching capacity mode on a real table is rate-limited (**[unverified]** current limit) and on-demand is outside the free provisioned capacity, so the drift uses SQS and S3, which are free and unrestricted.
- **Starting files:** `main.tf` (bucket with `retention=30d`, queue with `345600`), `provider.tf`, `backend.tf`. `editorFiles: [main.tf]`.
- **setup.sh:** apply, then `aws s3api put-bucket-tagging` with `debug=true`, `Track`, `AttemptId` (keep the sweep tags) and `aws sqs set-queue-attributes --attributes MessageRetentionPeriod=1209600`.
- **Hints:** `terraform plan -refresh-only` (https://developer.hashicorp.com/terraform/cli/commands/plan); codify the retention in `main.tf`; apply to revert the tags; `terraform refresh` is deprecated (https://developer.hashicorp.com/terraform/cli/commands/refresh).
- **Passing:** code and AWS both say 1209600; the tags are back; clean plan.
- **check.sh assertions:**
  1. `retention-codified`: `aws sqs get-queue-attributes --attribute-names MessageRetentionPeriod` is `1209600` **and** `addr_attr aws_sqs_queue.jobs message_retention_seconds` is `1209600`.
  2. `tags-reverted`: `get-bucket-tagging` has `retention=30d` and no `debug` key.
  3. `no-ignore`: `grep -q ignore_changes main.tf` is false (https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).
  4. `clean-plan`: `tf_plan_code` is 0. SQS attribute changes can take time to show (**[unverified]** delay); use `retry` on assertion 1.
- **Cleanup:** destroy (bucket needs `force_destroy` only if objects exist; none here). **Cost:** free.
- **Interview link:** I2, B5.

#### L7. `tf-remote-backend`: Move local state to S3 with native locking (lab)
- **Scenario:** the project has local `terraform.tfstate` with two resources (an SQS queue and an SSM standard parameter). Move it to the Learner's state bucket, key `attempts/<id>/l7.tfstate`, with `use_lockfile = true` and no DynamoDB, without recreating anything.
- **Starting files:** `main.tf`, `provider.tf`, empty `backend.tf`; `lab.md` prints the state bucket name. `editorFiles: [backend.tf]`.
- **setup.sh:** tfvars, `init` with local state, `apply`; save the state's `lineage` to `/var/lab/lineage`. The state bucket already exists (created once by the app's bootstrap, versioned: Part 4.6), so the Lab role needs no `CreateBucket`.
- **Hints:** backend block from Part 4.6; `terraform init -migrate-state` (https://developer.hashicorp.com/terraform/cli/commands/init); `-reconfigure` migrates nothing; delete the local file after verifying.
- **Passing:** remote state holds both resources with the original lineage, local state is gone, plan is clean.
- **check.sh assertions:**
  1. `remote-state`: `aws s3api head-object --bucket "$STATE_BUCKET" --key attempts/$ATTEMPT_ID/l7.tfstate`.
  2. `same-lineage`: `aws s3 cp s3://$STATE_BUCKET/attempts/$ATTEMPT_ID/l7.tfstate - | jq -r .lineage` equals `/var/lab/lineage` (lineage semantics: https://developer.hashicorp.com/terraform/cli/commands/state/push).
  3. `resources`: `terraform state list | grep -vc '^data\.'` is 2 (the queue and the parameter; the `aws_caller_identity` data source is listed too and is excluded).
  4. `lockfile-config`: `grep -q 'use_lockfile *= *true' backend.tf` and no `dynamodb_table` (https://developer.hashicorp.com/terraform/language/backend/s3).
  5. `local-gone`: no `terraform.tfstate` with resources in `/lab`.
  6. `clean-plan`: `tf_plan_code` **without** `-lock=false`, result 0 (also proves the `.tflock` permissions work).
- **Cleanup:** destroy from whichever state is current; if the sandbox died before migration, local state is lost and the `AttemptId` sweep deletes the queue and parameter. Then delete the Attempt's state keys.
- **Cost:** free (SSM standard parameter: "No additional charge": https://docs.aws.amazon.com/systems-manager/latest/userguide/parameter-store-advanced-parameters.html).
- **Interview link:** I6, I7, B2.

### Senior

#### L8. `tf-removed-handoff`: Stop managing a bucket without deleting it (lab)
- **Scenario:** the platform team now owns `tftrack-shared-<tail>`, which your stack created next to a queue. Remove it from your configuration and state without deleting it or its objects.
- **Starting files:** `main.tf` with the bucket and an SQS queue, `provider.tf`, `backend.tf`; setup applies it and uploads `keep.txt`. `editorFiles: [main.tf]`.
- **Hints:** delete the `resource` block and add `removed { from = aws_s3_bucket.shared  lifecycle { destroy = false } }` (https://developer.hashicorp.com/terraform/language/block/removed); `terraform state rm` also works but is not reviewed in a plan (https://developer.hashicorp.com/terraform/cli/commands/state/rm).
- **Passing:** bucket and object still exist, bucket not in state, queue untouched, clean plan.
- **check.sh assertions:**
  1. `bucket-alive`: `aws s3api head-object --bucket "$B" --key keep.txt` exits 0 (`$B` saved by setup).
  2. `not-in-state`: `terraform state list | grep -q aws_s3_bucket` is false.
  3. `removed-block`: a `removed` block whose `from` is the bucket and `destroy = false` (grep across `*.tf`), or accept `state rm` if the Lab allows it.
  4. `queue-kept`: queue still in state and its `CreatedTimestamp` equals the saved value.
  5. `clean-plan`: `tf_plan_code` is 0.
- **Cleanup (important):** after the Lab passes, the bucket is deliberately outside state, so `terraform destroy` will not remove it. It still carries the default `AttemptId` tag, so `teardown.sh` deletes it with `aws s3 rb --force` after a `GetResources` lookup (Part 4.4). Self-test must prove this.
- **Cost:** free.
- **Interview link:** I11, S9.

#### L9. `tf-lifecycle-protect`: Protect the table, replace the queue without a gap (lab)
- **Scenario:** DynamoDB table `tftrack-orders-<suffix>` (PROVISIONED 1/1) must never be destroyed by Terraform. Queue `tftrack-jobs-<suffix>-${var.release}` is renamed on every release and consumers must never find it missing, so the new one must exist before the old one goes.
- **Starting files:** `main.tf` with the table and the queue, no `lifecycle` blocks, `provider.tf`, `backend.tf`; applied by setup. `editorFiles: [main.tf]`.
- **Passing:** a destroy plan is rejected because of the table; a rename plans create-then-delete for the queue.
- **check.sh assertions:**
  1. `prevent-destroy`: `terraform plan -destroy -lock=false` exits 1 and the log mentions `prevent_destroy` (behaviour: https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle; exact error text **[unverified]**, match loosely).
  2. `cbd-order`: `terraform plan -lock=false -var release=checkrun -out=/tmp/r.tfplan`, then the queue's `change.actions` in `terraform show -json` is `["create","delete"]` (both orders are valid action lists: https://developer.hashicorp.com/terraform/internals/json-format; that this order means `create_before_destroy` is **[unverified]** as a quoted statement).
  3. `table-untouched`: in that plan the table's actions are `["no-op"]`.
  4. `clean-plan`: with the default `release`, `tf_plan_code` is 0.
- The check only plans the rename, so it creates nothing.
- **Cleanup (important):** `prevent_destroy` makes `terraform destroy` fail on purpose. `teardown.sh` therefore deletes the table through the tag sweep (`aws dynamodb delete-table`), then runs `terraform destroy` for the rest, or removes the table from state first with a `removed` block in a teardown-only override file (**[unverified]** which is cleaner; test in self-test).
- **Cost:** free with PROVISIONED 1/1 (inside the 25 RCU/WCU always-free capacity: https://aws.amazon.com/dynamodb/pricing/on-demand/). An on-demand table would be billed per request outside that offer, so the starting files pin `billing_mode = "PROVISIONED"`.
- **Interview link:** I10, S10.

#### L10. `tf-stale-lock`: Clear a dead runner's lock and finish its work (break-and-fix)
- **Scenario:** a CI runner was killed while it held the state lock. The S3 backend (native lock file) is locked, and the runner had already created queue `tftrack-billing-dlq-<suffix>`, which never made it into state. Get back to a clean plan without destroying anything that exists.
- **Starting files:** `backend.tf` (state bucket, `use_lockfile = true`), `main.tf` declaring two queues, `provider.tf`.
- **setup.sh (real lock, real format):** apply with only the first queue declared; create the DLQ with the AWS CLI, tagged `Track` and `AttemptId`, and save its `CreatedTimestamp`; then start `terraform console` in the background, which "holds a lock on the state" (https://developer.hashicorp.com/terraform/cli/commands/console), wait until `aws s3api head-object --key attempts/$ATTEMPT_ID/terraform.tfstate.tflock` succeeds (the lock file is the key plus `.tflock`: https://developer.hashicorp.com/terraform/language/backend/s3), and `kill -9` it. Terraform itself writes the lock info, so no lock JSON has to be faked. Whether `console` takes the lock with the S3 backend exactly as the docs say: **[unverified]**, self-test proves it.
- **Hints:** read the lock ID in the error (https://developer.hashicorp.com/terraform/language/state/locking); confirm the holder is gone (`lab.md` says the runner was terminated); `terraform force-unlock <ID>` (https://developer.hashicorp.com/terraform/cli/commands/force-unlock); back up with `state pull`; `import` the orphaned DLQ (its id is the queue URL **[unverified]** for `aws_sqs_queue`) rather than letting Terraform create it again (https://developer.hashicorp.com/terraform/language/block/import).
- **Passing:** no lock object, both queues in state, the original DLQ kept, clean plan.
- **check.sh assertions:**
  1. `unlocked`: `head-object` on the `.tflock` key fails.
  2. `dlq-adopted`: the DLQ address is in `terraform state list`, and its `CreatedTimestamp` equals the saved value (not recreated).
  3. `same-lineage`: remote state `lineage` equals the value setup saved (nobody replaced the state with `push -force`: https://developer.hashicorp.com/terraform/cli/commands/state/push).
  4. `clean-plan`: `tf_plan_code` **without** `-lock=false`, result 0 (proves the lock is gone).
- **Cleanup:** destroy, then delete the state and any `.tflock` key; the sweep catches the DLQ if it was never imported.
- **Cost:** free.
- **Interview link:** S1, S3, I1.

#### L11. `tf-secret-leak`: Get the password out of state (break-and-fix)
- **Scenario:** `main.tf` generates a password with `random_password`, stores it in SSM Parameter Store as a standard `SecureString` (encrypted with the AWS managed `aws/ssm` key), and outputs it with `sensitive = true`. Security found it in the state file. Change the configuration so the parameter still gets a generated value, but neither state nor outputs contain it.
- **Starting files:** `main.tf`, `outputs.tf`, `provider.tf`, `backend.tf`; applied by setup. `editorFiles: [main.tf, outputs.tf]`.
- **Hints:** `sensitive` only redacts output (https://developer.hashicorp.com/terraform/language/state/sensitive-data); ephemeral resources are never written to state (1.10) and write-only arguments pass values without persisting them (1.11) (same page); look for an ephemeral `random_password` and `value_wo` / `value_wo_version` on `aws_ssm_parameter`. Availability in the pinned provider versions: **[unverified]**; the Lab must pin versions that have them.
- **Passing:** the parameter holds a value, the value appears nowhere in state, no output exposes it, the value was rotated, clean plan.
- **check.sh assertions:**
  1. `param-set`: `aws ssm get-parameter --name /tftrack/<suffix>/db_password --with-decryption --query Parameter.Value --output text` is non-empty (kept in a shell variable, never printed; the Lab role needs `ssm:GetParameter` and `kms:Decrypt` via the `aws/ssm` key: **[unverified]** exact permissions).
  2. `not-in-state`: `terraform state pull | grep -cF "$value"` is 0 (https://developer.hashicorp.com/terraform/cli/commands/state/pull).
  3. `not-in-outputs`: `terraform output -json | grep -cF "$value"` is 0 (`-json` prints sensitive values in plain text: https://developer.hashicorp.com/terraform/cli/commands/output).
  4. `rotated`: the value differs from the one setup recorded as a hash (`sha256sum`), so the leaked value is no longer in use.
  5. `clean-plan`: `tf_plan_code` is 0.
- **Cleanup:** destroy deletes the parameter; the state object in S3 still holds the old leaked value in earlier versions because the bucket is versioned, so `teardown.sh` deletes all versions of the Attempt's state keys (this is itself a teaching point for S4).
- **Cost:** free: standard parameters have "No additional charge" (https://docs.aws.amazon.com/systems-manager/latest/userguide/parameter-store-advanced-parameters.html); AWS managed KMS keys are free to store and the first 20,000 requests a month are free (https://aws.amazon.com/kms/pricing/). **Do not** build this Lab on Secrets Manager (USD 0.40 per secret per month: https://aws.amazon.com/secrets-manager/pricing/) or a customer managed KMS key (USD 1 per month, prorated hourly: https://aws.amazon.com/kms/pricing/).
- **Interview link:** S4, B7.

#### L12. `tf-write-a-test`: Write `terraform test` for a module (lab)
- **Scenario:** `modules/bucket` creates a bucket whose name must start with `tftrack-` (a `validation` block), enables versioning and outputs the ARN. Write `tests/bucket.tftest.hcl` proving: a good name plans with versioning on; a bad name is rejected; an apply run creates the bucket and the test cleans it up.
- **Starting files:** `modules/bucket/{main,variables,outputs}.tf`, root `main.tf`, `provider.tf`, empty `tests/bucket.tftest.hcl`. `editorFiles: [tests/bucket.tftest.hcl]`.
- **Hints:** `run` blocks with `command = plan`; `expect_failures = [var.name]`; the default `command = apply` creates real resources and destroys them at the end of the file, in reverse run order (https://developer.hashicorp.com/terraform/language/tests); `mock_provider "aws" {}` (1.7) for plan-only runs (https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md).
- **Passing:** tests pass, include each kind of run, fail when the module is broken, and leave nothing behind.
- **check.sh assertions:**
  1. `tests-pass`: `terraform test` exits 0 (https://developer.hashicorp.com/terraform/cli/commands/test).
  2. `has-runs`: the file has a `command = plan` run, an `expect_failures`, and a run without `command = plan` (grep).
  3. `catches-bug` (mutation test): copy `/lab` to `/tmp/mut`, delete the `validation` block, and run `terraform test -filter=...` limited to plan runs: it must fail.
  4. `catches-bug-2`: mutant sets versioning to `Suspended`; plan runs must fail.
  5. `cleaned-up`: `GetResources` with `AttemptId=<id>` and type `s3:bucket` returns no bucket created by the test run (default tags reach test runs through the `TF_AWS_DEFAULT_TAGS_*` env vars: **[unverified]** that `terraform test` passes the environment to the provider unchanged).
- **Time and cost:** each apply-mode run creates and deletes a real bucket, and the mutants should run plan-only (ideally with `mock_provider`) so the check makes no AWS changes and stays under 180 s (**[unverified]** timing). Free.
- **Cleanup:** `terraform test` destroys its own resources; the sweep catches leftovers from failed runs.
- **Interview link:** I12, B6.

### 3.x Lab ideas considered and left out

- **Module extraction with `moved`**: folded into L5 as a variant to stay within 12.
- **IAM Labs** (roles, policies): would need IAM write access for the Lab role, which the guardrail denies, and IAM changes propagate slowly (Part 4.6). Better as Interview Questions.
- **EC2, NAT, RDS, Lambda Labs**: they cost money or need broad permissions; none is needed to teach the Terraform skills above.
- **Workspaces Lab** (`workspace new/select`, `terraform.workspace` in names): cheap to add later; each workspace is another state key under the Attempt prefix.

## Part 4: AWS account facts

Researched 2026-12-14. Provider docs are cited from the provider repo's `website/docs` (the registry page renders client-side and could not be fetched).

### 4.1 Credentials: short-lived only, injected as environment variables

- **No static keys anywhere.** The AWS provider docs: "Hard-coded credentials are not recommended in any Terraform configuration", with the risk of leaking them through a committed file (https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/index.html.markdown). The AWS CLI guide ranks long-term IAM user keys "(Not recommended)" and recommends short-term credentials from console sign-in or IAM Identity Center (https://docs.aws.amazon.com/cli/latest/userguide/cli-chap-authentication.html).
- **How the provider finds them:** provider arguments, then environment variables, then shared credentials and config files, then container credentials, then instance profile. Env vars: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (needed for STS credentials), `AWS_PROFILE`, `AWS_REGION` (provider docs, same URL). The provider also has an `assume_role` block, and "Environment variables cannot be used to assume IAM roles" (same page).
- **How the AWS CLI finds them:** command-line options, then environment variables, then assume-role config, web identity, IAM Identity Center, credentials file, custom process, config file, container, instance profile (https://docs.aws.amazon.com/cli/latest/userguide/cli-chap-authentication.html). So env vars set by the backend win over anything else in the sandbox.
- **Recommended flow:**
  1. The Learner signs in on the host with IAM Identity Center (`aws sso login`) or console credentials (`aws login`); both give short-term credentials (CLI guide above).
  2. Per Attempt, the backend calls STS `AssumeRole` on a dedicated Lab role, with `DurationSeconds=3600` (default 3600, range 900 to the role's maximum of 1 to 12 hours; role chaining is capped at one hour), a session tag `AttemptId=<id>`, and optionally a session policy, which can only narrow the role ("the intersection of the role's identity-based policy and the session policies") (https://docs.aws.amazon.com/STS/latest/APIReference/API_AssumeRole.html).
  3. The backend passes `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`, `AWS_REGION` into each sandbox exec (terminal, setup, check) as environment variables. They are never written to `/lab`, the Lab content, SQLite or logs. `aws configure export-credentials --format env` prints a profile's resolved credentials as `export AWS_...` lines and is a simple way for the backend to get them from an SSO profile (https://docs.aws.amazon.com/cli/latest/reference/configure/export-credentials.html).
  4. Credentials expire (one hour by default, at most one hour when chained), so the backend refreshes them for long Attempts, and teardown must run with fresh credentials (design inference, **[unverified]** until built).
- **Wrong-account guard:** set `allowed_account_ids = [<sandbox account id>]` in the Lab provider block; it "helps prevent accidentally running against the wrong account" (provider docs above).

### 4.2 Blast radius: a dedicated sandbox account, one region, Track tags

- **Account:** a dedicated sandbox AWS account used only for this Track, so nothing else can be touched. If it is a member account of an AWS Organization, an SCP can cap it: SCPs "don't affect users or roles in the management account", restrict member accounts "including the member account's root user", and need an organization with all features enabled (https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps.html). A single standalone account can still use a permissions boundary.
- **Permissions boundary on the Lab role:** a managed policy that sets "the maximum permissions that an identity-based policy can grant"; the effective permissions are the intersection, and with an SCP all three must allow the action (https://docs.aws.amazon.com/IAM/latest/UserGuide/access_policies_boundaries.html). The `iam:PermissionsBoundary` condition key forces any role or user the Lab creates to carry the same boundary (same page, delegation example).
- **Condition keys (quoted from https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_condition-keys.html):**
  - `aws:RequestedRegion`: "compare the AWS Region that was called in the request with the Region that you specify in the policy". Caveat on the same page: "IAM calls are always made to the us-east-1 Region", so a region deny must exempt global services (the page points to a `NotAction` workaround) or the Lab cannot even call STS/IAM.
  - `aws:RequestTag/tag-key`: "compare the tag key-value pair that was passed in the request with the tag pair that you specify in the policy". Use it on create actions to require `Track=terraform` and an `AttemptId`.
  - `aws:ResourceTag/tag-key`: "compare the tag key-value pair that you specify in the policy with the key-value pair attached to the resource"; it is present only for resources that support tag-based authorization. Use it on update and delete actions.
  - `aws:TagKeys`: compare the tag keys in a request; AWS recommends it "to define what tag keys are allowed" (multivalued, use `ForAllValues`/`ForAnyValue`).
- **S3 caveat:** for general purpose buckets, `aws:ResourceTag` is evaluated only after ABAC is enabled on the bucket (launched November 2025, opt-in per bucket, and once on, `PutBucketTagging` is blocked in favour of `TagResource`) (https://aws.amazon.com/blogs/aws/introducing-attribute-based-access-control-for-amazon-s3-general-purpose-buckets/ ; https://docs.aws.amazon.com/AmazonS3/latest/userguide/buckets-tagging.html). Simpler and older: scope S3 by bucket ARN prefix, `arn:aws:s3:::tftrack-*`.
- **Recommended guardrail** (policy shape; exact action lists **[unverified]** until tested with the IAM policy simulator):
  1. Lab role identity policy: allow only `s3`, `dynamodb`, `sqs`, `sns`, `ssm`, `tag` (Resource Groups Tagging API) and `sts:GetCallerIdentity`; S3 limited to `arn:aws:s3:::tftrack-*`; creates require `aws:RequestTag/Track = terraform`; updates and deletes on DynamoDB, SQS, SNS, SSM require `aws:ResourceTag/Track = terraform`.
  2. Deny everything where `aws:RequestedRegion` is not the Track region, with a `NotAction` exemption for global services (`iam:*`, `sts:*`, `organizations:*`, `budgets:*`, ...).
  3. No IAM write actions at all: no Lab creates IAM resources, which also avoids IAM eventual-consistency waits (4.6).
  4. The same policy attached as the role's permissions boundary, and, if the account is in an Organization, an SCP with the region deny and a deny on cost-heavy services (EC2, NAT gateways, RDS, KMS `CreateKey`, Secrets Manager `CreateSecret`).
- **Read-only gap:** `List*`/`Describe*` calls often do not support resource tags, so the Learner can read everything in the region; a dedicated account makes that harmless (inference from the `aws:ResourceTag` availability note above).

### 4.3 Cost

- **2025 Free Tier change.** New accounts now choose a **Free account plan** or a **Paid account plan**; new customers get USD 100 in credits plus up to USD 100 more for activities. The free plan lasts "up to six months" or until credits are used, and free-plan accounts "don't have access to certain AWS services" (https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/free-tier.html). When the free plan ends, the account is suspended; AWS keeps the data 90 days and then erases the account unless it is upgraded (https://aws.amazon.com/free/free-tier-faqs/). Joining an Organization ends credit-earning activities (same FAQ). So a free-plan account is a poor long-term sandbox: use a paid-plan account (credits still apply) with a budget alert. The 2025-07-15 cut-over date and the fate of older accounts' 12-month Free Tier are not stated on the pages read: **[unverified]**.
- **Always Free covers the Labs' core services:** "over 30 always free AWS services" with monthly limits (free-tier page above). Documented amounts:
  - SQS: "All customers can make 1 million Amazon SQS requests for free each month" (https://aws.amazon.com/sqs/pricing/).
  - DynamoDB: 25 GB storage and 25 WCU plus 25 RCU of **provisioned** capacity per Region per payer account; on-demand requests are not in that offer (https://aws.amazon.com/dynamodb/pricing/on-demand/). Labs therefore use `billing_mode = "PROVISIONED"` with 1 RCU and 1 WCU, except where a Lab switches mode on purpose.
  - SSM Parameter Store: standard parameters have "No additional charge"; advanced parameters are charged (https://docs.aws.amazon.com/systems-manager/latest/userguide/parameter-store-advanced-parameters.html).
  - S3, SNS: free allowances exist but amounts were not on the pages read: **[unverified]**. Lab usage is a few requests and kilobytes.
- **Resources that cost money (avoid or keep short):**
  - KMS customer managed key: "$1/month (prorated hourly)"; keys scheduled for deletion are not charged; 20,000 requests a month free (https://aws.amazon.com/kms/pricing/). Labs use the AWS managed `aws/ssm` key for SecureString, not their own key.
  - Secrets Manager secret: USD 0.40 per secret per month (the pricing examples prorate by the hour) plus USD 0.05 per 10,000 API calls (https://aws.amazon.com/secrets-manager/pricing/). Labs use SSM SecureString instead. Whether a secret pending deletion is billed: **[unverified]**.
  - NAT gateways, EC2, RDS: not used by any Lab, and denied by the guardrail (pricing not researched).
- **Budgets:** a monthly cost budget with actual and forecasted alerts to email or SNS; data "is updated up to three times a day", so an alert can arrive after the money is spent; budget actions can attach a deny policy automatically (https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-managing-costs.html). Set a small budget (for example USD 5) with an action that denies the Lab role. Whether budgets themselves are free: **[unverified]**.

### 4.4 Cleanup

- **Tag everything with the Attempt:** the provider's `default_tags` block applies tags to every resource the provider manages; resources can override a value but cannot drop a default tag. Default tags can also come from `TF_AWS_DEFAULT_TAGS_<tag_key>` environment variables, and provider configuration wins if both are set (https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/index.html.markdown). So the backend sets `TF_AWS_DEFAULT_TAGS_Track=terraform` and `TF_AWS_DEFAULT_TAGS_AttemptId=<id>` in the sandbox env, and Lab files need no tag code. Anything `setup.sh` creates with the AWS CLI must pass the same tags explicitly.
- **Teardown runs `terraform destroy -auto-approve`** in `/lab` (and in every extra root a Lab uses) when an Attempt is Passed or Given up, before the sandbox is removed. Buckets that hold objects need `force_destroy = true`, which "empties the bucket, including locked objects" and only acts at destroy time (https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/r/s3_bucket.html.markdown).
- **Sweep for orphans** (abandoned Attempts, failed destroys, objects the Learner created by hand): Resource Groups Tagging API `GetResources` with `TagFilters` `Key=AttemptId` (or `Track=terraform`) lists ARNs in the current Region. It is regional and paginated, does not return untagged resources, and may return previously tagged resources with an empty tag set (https://docs.aws.amazon.com/resourcegroupstagging/latest/APIReference/API_GetResources.html). The sweeper deletes per service (`s3 rb --force`, `sqs delete-queue`, `dynamodb delete-table`, `ssm delete-parameter`, `sns delete-topic`), runs at app start and on a timer, and only touches `Track=terraform` resources. Untagged leftovers need Resource Explorer `tag:none` (same page).
- **Cleanup is part of every Lab's self-test:** after the Solution passes, teardown runs, and a `GetResources` call for that `AttemptId` must return nothing (design proposal).

### 4.5 Naming

- General purpose bucket names "must be unique across all AWS accounts in all the AWS Regions within a partition"; a deleted name may be taken by another account, which then "can therefore potentially receive requests intended for the deleted bucket" (https://docs.aws.amazon.com/AmazonS3/latest/userguide/bucketnamingrules.html).
- Options: `bucket_prefix` ("Creates a unique bucket name beginning with the specified prefix", at most 37 characters) (https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/r/s3_bucket.html.markdown); or the **account regional namespace**: names end with `-<account id>-<region>-an`, and "New general purpose buckets created in your account regional namespace are unique to your account and can never be re-created by another account" (https://docs.aws.amazon.com/AmazonS3/latest/userguide/bucketnamingrules.html); the provider has `bucket_namespace = "account-regional"` (provider page above). Recommendation: `tftrack-<lab>-<attemptid>-<account>-<region>-an` in the account regional namespace, so names are predictable for `check.sh`, never collide with other accounts, and differ per Attempt. Watch the 63-character limit. Which provider version added `bucket_namespace`: **[unverified]**.
- Other names (queues, tables, parameters) are per account and Region; add the Attempt id anyway, because SQS needs "at least 60 seconds before creating a queue with the same name" after a delete (https://docs.aws.amazon.com/AWSSimpleQueueService/latest/APIReference/API_DeleteQueue.html).

### 4.6 S3 backend on real AWS, timing and eventual consistency

- **State bucket:** one per Learner, created once by the app's own bootstrap (not by any Lab), versioned and encrypted, named in the account regional namespace, for example `tftrack-state-<account>-<region>-an`. Each Attempt uses key `attempts/<attemptid>/terraform.tfstate`. Lab role access is limited to that key prefix.

```hcl
terraform {
  backend "s3" {
    bucket       = "tftrack-state-111122223333-us-east-1-an"
    key          = "attempts/ATTEMPT_ID/terraform.tfstate"   # -backend-config=key=... from setup.sh
    region       = "us-east-1"
    use_lockfile = true      # S3-native lock, GA in 1.11; no DynamoDB table
    encrypt      = true
  }
}
```

- `use_lockfile` needs `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject` on `<key>.tflock`; DynamoDB locking is deprecated; enable bucket versioning for recovery (https://developer.hashicorp.com/terraform/language/backend/s3 ; https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md). Credentials come from the same env vars as the provider.
- **Network:** Labs now need internet to reach AWS. The spec's "offline once the image mirror is warm" goal no longer holds for this Track (spec: `.scratch/devops-trainer-mvp/spec.md`, Solution section).
- **Eventual consistency:** "Any changes that you make in IAM (or other AWS services) ... take time to become visible", and AWS recommends verifying propagation before depending on a change (https://docs.aws.amazon.com/IAM/latest/UserGuide/troubleshoot_general.html). Checks that read right after an apply should retry for a few seconds, like the Docker checks' `seq 15` loops. SQS deletes take up to 60 seconds (DeleteQueue page above).
- **Timing:** real API latency for these Labs was not measured: **[unverified]**. S3, SQS, SNS and SSM creates are usually seconds; DynamoDB tables must reach `ACTIVE` (**[unverified]** typical time). Measure one apply plus check per Lab during self-test before setting `checkTimeoutSeconds`.

## [unverified] list

Each item is marked inline where it appears. Revised 2026-12-14 for real AWS: all LocalStack items were removed (no longer applicable). Grouped so the Lab author knows what to verify in self-test.

**AWS account, guardrails and cost**
1. Exact action lists of the Lab role policy, permissions boundary and SCP (Part 4.2); test them with the IAM policy simulator before use.
2. Exact permissions for reading an SSM SecureString encrypted with `aws/ssm` (L11).
3. The 2025-07-15 Free Tier cut-over date and what older accounts keep (pages read give the new plans, not the transition).
4. S3 and SNS Always Free amounts.
5. Whether a Secrets Manager secret pending deletion is billed.
6. Whether AWS Budgets themselves are free.
7. Credential refresh for Attempts longer than the STS session (design, not built).

**Real-AWS behaviour inside Labs**
8. Real `plan`/`apply`/`check` times per Lab against AWS from a 1 CPU sandbox, and typical DynamoDB table creation time; whether L12 fits in 180 s.
9. SQS attribute-change propagation delay (L6) and the current DynamoDB capacity-mode switch limit (why L6 avoids it).
10. That the provider manages the full tag set, so an out-of-band tag shows as drift (L5 avoids relying on it).
11. Whether `terraform console` takes the S3 lock exactly as documented, so L10's setup leaves a genuine stale lock after `kill -9`; and the import id of `aws_sqs_queue` (queue URL).
12. Whether `terraform test` passes `TF_AWS_DEFAULT_TAGS_*` through to the provider (L12 cleanup check).
13. Which provider version added `bucket_namespace` (account regional namespace); fall back to `bucket_prefix`.
14. Cleanest teardown for L9 (`prevent_destroy`): sweep first, or a teardown-only `removed` override.
15. Setup idempotency on return to an Active Attempt (depends on the lifecycle code).

**Sandbox and app (design inferences)**
16. All of section 3.0 that is design (tools in the sandbox image or a nested `hashicorp/terraform` container under Sysbox, read-only plugin-cache volume, `teardown.sh` contract, sweeper).

**Terraform and providers**
17. The index-shift explanation for `count` (the count page does not spell it out); demonstrate in L5.
18. `moved` blocks cannot be generated with `for_each` (not stated on the refactoring page).
19. `required_version` guidance (terraform block page not fetched).
20. Ephemeral `random_password` and `aws_ssm_parameter` `value_wo` in the pinned provider versions (L11).
21. How many `h1:` hashes `providers lock -platform` writes per platform (L3 threshold).
22. Exact `prevent_destroy` error text; `["create","delete"]` meaning `create_before_destroy` (json-format page lists both orders but does not explain).
23. Backend blocks not accepting variables in 1.15+ (1.15 added variables in module `source`).
24. Terraform Policy (`-policies`) language details; OPA/conftest usage (tool docs not fetched).
25. AWS provider argument names for managed master passwords and deletion protection; the AWS provider v6 upgrade guide.
26. `terraform_remote_state` vs data sources guidance (page not fetched).
27. `TF_VAR_` values ending up in state (follows from the state rule; not quoted).
28. Merge-queue advice (design point, not a Terraform doc statement).

**OpenTofu**
29. OpenTofu licence (MPL) and default registry (pages not fetched).
30. Whether OpenTofu has equivalents of ephemeral/write-only, `terraform query`, actions and Terraform Policy; state compatibility between the tools per version.

**Process**
31. Reddit could not be searched (domain blocked for the search tool), so no Reddit threads are cited. Medium posts were not used (often behind a login).

