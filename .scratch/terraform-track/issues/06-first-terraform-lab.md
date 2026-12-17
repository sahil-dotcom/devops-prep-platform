# 06: First Terraform Lab end to end

**What to build:** The Learner can do `tf-first-bucket` on the real AWS account: start, apply, Check, pass, leave. Nothing is left behind.

Source: [the Terraform Track spec](../spec.md), "Checks" and the syllabus; research Part 3.0 and L1.

**Blocked by:** 02, 05

**Status:** ready-for-agent

- [ ] `tracks/terraform/track.yaml` with the 12 Lab ids in syllabus order
- [ ] Shared starting files every Lab copies: `provider.tf` (`allowed_account_ids = [var.account_id]`, region from the environment, `bucket_tail` local) and `backend.tf` (S3, `use_lockfile = true`, not an editor file). Also the `check.sh` helpers: `r()`, `retry`, `tf_plan_code`, `plan_json`, `addr_attr`
- [ ] `setup.sh` pattern: idempotent; writes `suffix` into `terraform.auto.tfvars` on first run only; `terraform init -backend-config=bucket=... -backend-config=key=attempts/$TF_VAR_attempt/terraform.tfstate`. It first checks AWS is reachable and fails clearly if not
- [ ] `teardown.sh` pattern: `terraform destroy -auto-approve -input=false`, then delete every version of the Attempt's state objects; succeeds when nothing exists
- [ ] `tf-first-bucket` (lab): state holds the bucket and its versioning resource; AWS agrees; empty plan. With instructions, hints, Solution folder and `solution.md`
- [ ] Settle **[unverified]**: `bucket_namespace` in the pinned AWS provider; else use `bucket_prefix = "tftrack-first-"`
- [ ] Measured and noted: setup, Check and teardown times on real AWS
- [ ] By hand on the real app: pass the Lab, leave it, and confirm with `aws resourcegroupstaggingapi get-resources --tag-filters Key=AttemptId,Values=<id>` that nothing remains

## Comments

**2026-12-17, Claude:** spec change, see ticket 15 and the spec's "State" section: the bootstrap creates no state bucket; Labs use local state saved with the Attempt; only `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak` use a bucket the Learner creates and deletes from the Terraform Track page. So the shared starting files have no `backend.tf` and `setup.sh` runs a plain `terraform init`; the `teardown.sh` pattern deletes state objects only for `stateBucket` Labs. `tf-first-bucket` uses local state.
