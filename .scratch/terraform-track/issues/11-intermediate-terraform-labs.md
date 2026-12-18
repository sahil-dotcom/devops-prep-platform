# 11: Intermediate Terraform Labs

**What to build:** The Learner can do the four Intermediate Labs from the syllabus, each verified by self-test.

Source: [the Terraform Track spec](../spec.md), syllabus; research Part 3, L4 to L7.

**Blocked by:** 07

**Status:** done

- [x] `tf-import-bucket` (lab): the bucket, made by `setup.sh` with the AWS CLI and both tags, is in state through an `import` block, not recreated; business tags unchanged; empty plan
- [x] `tf-count-to-for-each` (lab): `q["orders"]` and `q["refunds"]` in state; the original queues survive (same `CreatedTimestamp`); payments gone; empty plan
- [x] `tf-drift` (break-and-fix): drift is an SQS retention change plus S3 tags; code and AWS agree; tags restored; empty plan
- [x] `tf-remote-backend` (lab): starts on local state on purpose; remote state holds both resources with the original lineage; local state gone; empty plan. Teardown also handles the case where the Learner never migrated
- [x] DynamoDB, where used, pinned to `PROVISIONED` 1/1
- [x] Each has instructions, ordered hints, a Solution folder, `solution.md` and `teardown.sh`, and passes self-test including step 7

## Comments

**2026-12-17, Claude:** spec change, see ticket 15 and the spec's "State" section: the bootstrap creates no state bucket; Labs use local state saved with the Attempt; only `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak` use a bucket the Learner creates and deletes from the Terraform Track page. `tf-remote-backend` sets `stateBucket: true`.

**2026-12-18, implementation notes**

- **Built:** `tracks/terraform/labs/tf-import-bucket/`, `tf-count-to-for-each/`, `tf-drift/` and `tf-remote-backend/`, each from `tracks/terraform/lab-template/` (`provider.tf`, `versions.tf`, lock file, the `check.sh` helpers, `setup.sh`), with `lab.md`, five or six ordered hints, `solution/`, `solution.sh` (an apply, or for L7 the migration), `solution.md`, `teardown.sh` and a passing `selftest.json`. Only S3, SQS and one SSM standard parameter. No Lab uses DynamoDB, so the PROVISIONED 1/1 box holds trivially.
- **Setup idempotency:** each `setup.sh` that applies does so only while state lacks the Lab's resources (with `count` or with `for_each` addresses for L5), because the Learner's files go in after setup and the starting `main.tf` would undo their work. `tf-drift` makes its hand changes only in the same run as that apply (shortcut, commented: a setup cut off between the two leaves no drift; Reset fixes it).
- **`tf-import-bucket`:** setup keeps the suffix in state with a first apply of nothing but the output, then makes `tftrack-legacy-<tail>` with the AWS CLI in the account regional namespace, versioned, tagged `team`, `env`, `Track`, `AttemptId`, with `marker.txt`. Teardown deletes that bucket with every version whether or not it was imported, then destroys. Five criteria as in research L4.
- **`tf-count-to-for-each`:** creation times saved in `/var/lab/created-<name>` (shortcut, commented: a rebuilt sandbox reads them again). `payments-gone` decides from state, and gives AWS the 15 s retry window. Four criteria: **deviation**, research's `moved-kept` (count of `moved` blocks) is left out, as the ticket does not ask for it and `terraform state mv` is also a zero-destroy refactor.
- **`tf-drift`:** four criteria as in research L6. The tags are read once, without `retry`: on the untouched state 15 retries (an AWS CLI start each, seconds on one CPU) took Check to 130 s.
- **`tf-remote-backend`** (`stateBucket: true`, `editorFiles: [backend.tf]`): key `attempts/<AttemptId>/terraform.tfstate`. The Solution is a partial `backend "s3" { use_lockfile = true }` with bucket and key passed by `init -migrate-state -force-copy -backend-config=...`. Five criteria: `remote-state`, `resources` (exactly the queue and the parameter in the S3 copy), `lockfile-config`, `local-gone` (no `terraform.tfstate` under `/lab` holding managed resources), `clean-plan` without `-lock=false`. **Deviation, from the ticket and research:** no lineage criterion. Measured twice with Terraform 1.17.3, interactive and with `-force-copy`: `init -migrate-state` from local to S3 writes the copy with a **new lineage** and serial 1, empties the local `terraform.tfstate` (0 bytes) and keeps `terraform.tfstate.backup`. The first self-test failed on `same-lineage` for that reason. A fresh backend (`-reconfigure`) holds neither resource, so `resources` plus the clean plan prove the migration. On a rebuilt sandbox after migration, setup takes the suffix from the S3 state and tells the Learner to `terraform init` again. **Teardown** rewrites `backend.tf` itself, then destroys from the S3 state when it holds resources, then from local state when it does, then deletes every version under `attempts/<AttemptId>/` (state and `.tflock`) while the bucket exists. Checked by hand through the Lab role: never migrated, with a backend written but not initialised, teardown destroyed both resources in 67 s and left no tagged resource and no state version.
- **`setupTimeoutSeconds: 240`** on all four (setup applies; measured 43 to 78 s for `setup.sh`). Check stays at the default 180 s (measured 19 to 41 s, one outlier below). Teardown measured 22 to 95 s, under the fixed 180 s.
- **Server code change:** `server/selftest.ts` skips a `stateBucket` Lab (SKIP, no `selftest.json` written) with "Create the state bucket on the Terraform Track page first" when `head-bucket` in the sandbox, with the Lab role, fails. Why: self-test must never create the Learner's bucket, matching the app's 409. The lookup is the option `stateBucketExists`, faked in `server/selftest.test.ts` with the fixture `st-tf-state-bucket`.
- **Self-test on real AWS** (us-east-1, WSL2 host, Sysbox, 2026-12-18), final runs, all PASS with step 7. Step times came from a temporary timing patch to `server/selftest.ts` and `server/attempts.ts`, not committed:
  - `tf-import-bucket`: setup 43 s, Check 26 s untouched, 30 to 31 s solved, `solution.sh` 26 s, teardown 22 s. An earlier pass took 393 s end to end.
  - `tf-count-to-for-each`: setup 66 s, Check 27 s and 26 to 28 s, `solution.sh` 57 s, teardown 61 s. An earlier pass: 428 s.
  - `tf-drift`: setup 59 s, Check 36 s and 36 to 41 s, `solution.sh` 24 s, teardown 62 s. Two earlier passes (one before the tag-retry fix).
  - `tf-remote-backend`: setup 64 s, Check 19 s and 29 s, `solution.sh` 15 s, teardown 95 s; 374 s end to end. The state bucket was made with `tracks/terraform/state-bucket.sh create` through the Lab role for these runs only, and deleted with `state-bucket.sh delete` straight after; `head-bucket` then returned 404.
  - After every run, `get-resources` for `Track=terraform`, the `tftrack-*` buckets, queues, tables and parameters all came back empty.
- **Outliers, not explained:** in four steps out of about 30, the time around a script was 100 to 250 s longer than usual (count's setup 178 s, drift's `solution.sh` 270 s, remote-backend's teardown 209 s and one Check 131 s), yet no script hit its `timeout`, so the extra time is outside the script: around the Docker exec, `putFile` or the stream's end. Worth a look if the Learner sees slow setups.
- **Warnings:** step 6 shows the known `terraform_required_version` and `terraform_required_providers` (ticket 09's shortcut). tflint on each whole folder plus Solution warns only `local.bucket_tail is declared but not used` for L5 and L7. `terraform fmt -check` passes; `validate` passes on files plus Solution, and `init` leaves the lock files unchanged.
