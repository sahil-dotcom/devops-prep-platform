# 06: First Terraform Lab end to end

**What to build:** The Learner can do `tf-first-bucket` on the real AWS account: start, apply, Check, pass, leave. Nothing is left behind.

Source: [the Terraform Track spec](../spec.md), "Checks" and the syllabus; research Part 3.0 and L1.

**Blocked by:** 02, 05

**Status:** done (all but the by-hand step, which is the Learner's; see the 2026-12-17 implementation note)

- [x] `tracks/terraform/track.yaml` with the 12 Lab ids in syllabus order
- [x] Shared starting files every Lab copies: `provider.tf` (`allowed_account_ids = [var.account_id]`, region from the environment, `bucket_tail` local) and `backend.tf` (S3, `use_lockfile = true`, not an editor file). Also the `check.sh` helpers: `r()`, `retry`, `tf_plan_code`, `plan_json`, `addr_attr`
- [x] `setup.sh` pattern: idempotent; writes `suffix` into `terraform.auto.tfvars` on first run only; `terraform init -backend-config=bucket=... -backend-config=key=attempts/$TF_VAR_attempt/terraform.tfstate`. It first checks AWS is reachable and fails clearly if not
- [x] `teardown.sh` pattern: `terraform destroy -auto-approve -input=false`, then delete every version of the Attempt's state objects; succeeds when nothing exists
- [x] `tf-first-bucket` (lab): state holds the bucket and its versioning resource; AWS agrees; empty plan. With instructions, hints, Solution folder and `solution.md`
- [x] Settle **[unverified]**: `bucket_namespace` in the pinned AWS provider; else use `bucket_prefix = "tftrack-first-"`
- [x] Measured and noted: setup, Check and teardown times on real AWS
- [ ] By hand on the real app: pass the Lab, leave it, and confirm with `aws resourcegroupstaggingapi get-resources --tag-filters Key=AttemptId,Values=<id>` that nothing remains

## Comments

**2026-12-17, Claude:** spec change, see ticket 15 and the spec's "State" section: the bootstrap creates no state bucket; Labs use local state saved with the Attempt; only `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak` use a bucket the Learner creates and deletes from the Terraform Track page. So the shared starting files have no `backend.tf` and `setup.sh` runs a plain `terraform init`; the `teardown.sh` pattern deletes state objects only for `stateBucket` Labs. `tf-first-bucket` uses local state.

**2026-12-17, implementation notes**

- **Shared starting files** live in `tracks/terraform/lab-template/`: `files/provider.tf`, `files/versions.tf`, `files/.terraform.lock.hcl`, `setup.sh`, `teardown.sh`, and `check.sh` (the helpers only). Each Lab copies them, because the app streams each script into the sandbox on its own, so nothing can be sourced. A test in `server/content.test.ts` checks that every Terraform Lab loads, has the template's `provider.tf`, has a `check.sh` that starts with the template's helpers, and does not make `provider.tf` an editor file. No `backend.tf`, per the spec change above.
- **provider.tf:** `allowed_account_ids = [var.account_id]` (from `TF_VAR_account_id`). The region comes from `AWS_REGION`. `local.bucket_tail = "<suffix>-<account>-<region>-an"`, with the region from `data.aws_region.current.region`. It also has `output "suffix"`. **Deviation, a fix:** saved copies hold only the editor files and `terraform.tfstate`, so `terraform.auto.tfvars` is gone when the sandbox is rebuilt. If setup wrote a new suffix then, every name would change and the plan would replace the Learner's resources. So `setup.sh` reuses `terraform output -raw suffix` from the saved state when there is one, and makes a new suffix only when there is none (a new Attempt, or after a Reset). This also works for Labs with remote state. Checked on real AWS: leave an Active Attempt with an applied bucket, come back, and the suffix, the state and an empty plan are all the same.
- **setup.sh:** first `aws sts get-caller-identity`. If it fails, setup says "Cannot reach AWS with the Lab role's credentials..." with the CLI's error, and exits 1. Then a plain `terraform init -input=false`, then the suffix.
- **teardown.sh:** exits 0 with "Nothing in state to destroy." when `terraform.tfstate` is missing or holds no resources. This needs no provider and no AWS, so it is instant. Otherwise it runs `terraform destroy -auto-approve -input=false`. The template has no step for state-bucket objects: the three `stateBucket` Labs add their own (tickets 11 and 12).
- **check.sh helpers:** `r()`, `retry`, `tf_plan_code`, `plan_json` and `addr_attr`, plus `state_json`. That last one runs `terraform show -json` once per check and caches it in `/tmp/state.json`, which is cleared at the start of every check. Every `terraform show` starts the AWS provider, about 10 s on one CPU. The first version called it three times, and Check took 66 to 128 s.
- **`tf-first-bucket`:** five criteria: `in-state` (an `aws_s3_bucket`, and an `aws_s3_bucket_versioning` for it), `exists` (`head-bucket` with `retry`), `versioning` (`Enabled`), `tags` (`owner=learner`, plus `Track=terraform` and this Attempt's `AttemptId`, which proves the default tags flow from the environment), and `clean-plan` (`tf_plan_code` is 0). The Solution is `solution/main.tf`. It uses `force_destroy = true`, which `lab.md` tells the Learner to add, so teardown can delete a bucket that holds objects. No `setupTimeoutSeconds` or `checkTimeoutSeconds`: the defaults (120 s and 180 s) leave at least 2.5 times the measured time.
- **`bucket_namespace` settled:** AWS provider 6.75.0 (the pinned one) has `bucket_namespace` on `aws_s3_bucket`, per `terraform providers schema -json` in the sandbox image. With `bucket_namespace = "account-regional"`, the Lab role created, versioned, tagged and destroyed `tftrack-assets-<suffix>-111122223333-us-east-1-an` on real AWS, three times. The `tftrack-*` name scope covers it. No `bucket_prefix` fallback is needed. **For ticket 07:** the name is 55 characters plus the length of the AttemptId's row-id part. A `selftest-<random>` AttemptId fits in 63 only if `<random>` has at most 8 characters.
- **Measured on real AWS** (us-east-1, from this WSL2 host, Sysbox sandbox with 1 CPU and 1 GB, through the app's own flow with `stsAssumeRole`; three runs, 2026-12-17):
  - setup: 31 to 50 s on a new Attempt; 34 to 39 s on a rebuild with saved state. `terraform init` unpacks the provider from the mirror, which is most of it.
  - Check: 10 to 13 s before anything is applied; 32 to 48 s when solved (two Checks in a row each time).
  - `terraform apply` of the Solution (Learner's terminal): 22 to 30 s.
  - teardown, as leaving a Passed Attempt (app close, so destroying the sandbox is included): 24 to 27 s.
  - For reference: startup with the sweep, 15 to 33 s; `terraform show -json` 10 to 12 s; `terraform plan` with refresh 31 s, with `-refresh=false` 11 s.
  - After each run, `get-resources --tag-filters Key=Track,Values=terraform` returned nothing, and no `tftrack-*` bucket was listed.
- **The by-hand step is still open**, and it needs ticket 07 first. The app shows only verified Labs, and the self-test CLI does not yet give Terraform Labs credentials, so `tf-first-bucket` has no `selftest.json` and stays hidden in the real app. The measurements above used a copy of the content marked verified, the same way the tests do.
- **Known limit (ticket 09's shortcut):** the editor's tflint lints `main.tf` alone. On the correct Solution it shows two warnings: `terraform_required_version` and `terraform_required_providers`. Both are declared in `versions.tf`. Self-test step 6 will show the same two warnings. The fix is to send the Lab's other `.tf` files with the buffer, or to turn off those two rules for a single buffer.
- **Checks run, 2026-12-17:** the full `npm test` passed 61 of 61 (18 min). `npx tsc --noEmit` is clean. `terraform fmt -check` passes on the template and the Lab. `terraform validate` passes on `files/` plus the Solution in the sandbox image, and `init` leaves the shipped lock file unchanged. tflint passes on that folder with no findings.
