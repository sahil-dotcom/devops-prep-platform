# 10: Beginner Terraform Labs

**What to build:** The Learner can do the rest of the Beginner Labs from the syllabus, each verified by self-test.

Source: [the Terraform Track spec](../spec.md), syllabus; research Part 3, L2 and L3.

**Blocked by:** 07

**Status:** done

- [x] `tf-fix-validate` (break-and-fix): `fmt -check` and `validate` pass; the plan creates exactly the queue and the table; nothing applied
- [x] `tf-provider-pinning` (lab): constraint `~> 3.6`; the lock file has a 3.6.x version with hashes for both platforms; `init -lockfile=readonly` succeeds
- [x] Each has instructions, ordered hints, a Solution folder, `solution.md` and `teardown.sh`; free-tier services only
- [x] Each passes self-test, including step 7, and has its `selftest.json`; `checkTimeoutSeconds` set from the measured times

## Comments

**2026-12-17, implementation notes**

- **Built:** `tracks/terraform/labs/tf-fix-validate/` and `tracks/terraform/labs/tf-provider-pinning/`, each with `provider.tf`, `setup.sh`, `teardown.sh` and the `check.sh` helpers copied from `tracks/terraform/lab-template/`, plus `lab.md`, five ordered hints, `solution/`, `solution.md` and `selftest.json`. Only SQS, DynamoDB (PROVISIONED 1/1) and the random provider. Nothing is created in AWS by either Solution. No server code changed.
- **`tf-fix-validate`** (break-and-fix). `main.tf` has four faults: `var.nme`, `read_capacity = "one"`, `for_each` over a `list(string)` variable, and bad indentation. All are caught by `fmt -check` or `validate`, one batch at a time (checked: `validate` reports the undeclared variable and the `for_each` first, then the type error). `init` succeeds on the broken file. Five criteria: `fmt`, `valid` (the first error as message, with file and line), `plans` (`tf_plan_code` is 2; 0 means the Learner applied, and the message says to destroy), `same-intent` (the plan does only `create aws_dynamodb_table tftrack-orders-<suffix>` and `create aws_sqs_queue tftrack-orders-jobs-<suffix>`; this also covers "nothing applied"), `capacity` (planned `PROVISIONED 1 1`). **No `solution.sh`:** the Solution must not apply, and the `solution/main.tf` overlay is enough (self-test accepts an overlay or a script).
- **`tf-provider-pinning`.** Starting files: `versions.tf` with `random >= 3.0`, and a lock file as an untouched CI `init` on Linux writes it: random 3.9.1 with one `h1:`. Editor files: `versions.tf` and `.terraform.lock.hcl`. That way a rebuilt sandbox keeps the Learner's lock file, because saved copies hold only editor files and state. Four criteria: `constraint` (`terraform providers` reads `~> 3.6`), `lockfile` (the lock records `constraints = "~> 3.6"` and a 3.x version of at least 3.6), `readonly-init` (`init -lockfile=readonly` in a fresh copy), and `platforms`. For `platforms`, `providers lock -platform=linux_amd64 -platform=darwin_arm64 hashicorp/random` runs in that copy, and the random block's checksums must not change. That is exact per platform, without hard-coding hashes. It needs the registry, so it needs the internet. `solution.sh` runs `init` and that `providers lock`. `solution/.terraform.lock.hcl` is its output, for the Solution view.
- **Deviation, from the ticket and spec: the lock holds 3.9.1, not "a 3.6.x version".** The sandbox mirror has random 3.9.1 only (`tracks/terraform/sandbox/versions.tf`), and `~> 3.6` allows 3.9.1. 3.9.1 is also the registry's newest 3.x today. A lock at 3.6.x could not be installed in the sandbox: the mirror is the only install source for random, so `init` fails. So the check wants the constraint `~> 3.6`, as the ticket says, and a locked version that it allows.
- **Settled [unverified] research item 21:** `providers lock -platform` writes one `h1:` per platform, plus the release's `zh:` list (13 for random 3.9.1). Also checked: `providers lock` keeps an already-locked version (it does not pick the newest), and `init -lockfile=readonly` accepts a lock whose `constraints` line is stale. That is why the `lockfile` criterion reads that line.
- **Self-test on real AWS** (us-east-1, WSL2 host, Sysbox, 2026-12-17), both PASS, step 7 included:
  - `tf-fix-validate`: 145 s and 98 s end to end. Setup 19 s, Check 14 s untouched and 22 to 26 s solved, teardown 0.2 s (nothing in state).
  - `tf-provider-pinning`: 139 s. Setup 27 s, Check 14 s untouched and 24 to 27 s solved, `solution.sh` 25 s, teardown 0.2 s.
  - Step times came from a temporary timing patch to `server/selftest.ts`, which was not committed. No `checkTimeoutSeconds` or `setupTimeoutSeconds`: as with `tf-first-bucket`, the defaults (180 s and 120 s) leave more than 4 times the measured time.
  - After every run, `get-resources --tag-filters Key=Track,Values=terraform` and the `tftrack-*` buckets, queues and tables all came back empty.
- **Warnings:** step 6 shows the known `terraform_required_version` and `terraform_required_providers` on `fix-validate`'s `main.tf` (ticket 09's shortcut). tflint on each whole folder warns only `local.bucket_tail is declared but not used`, from the shared `provider.tf`: neither Lab makes a bucket. `terraform fmt -check` passes on everything except the deliberately unformatted starting `main.tf`. `validate` passes on files plus Solution, and `init` leaves the Solution lock file unchanged.
- **Not exercised:** teardown after a Learner applied in `tf-fix-validate` (a queue and a table). It is the template's `terraform destroy`, the same as `tf-first-bucket`'s.
- **Risk:** the shipped lock file already holds random 3.9.1, and `providers lock` and `init` keep it. A Learner who deletes the lock file after the registry publishes a newer 3.x would lock a version the sandbox mirror lacks, and `init` would fail. When the mirror's random version changes, update this Lab's `files/` and `solution/` lock files with it.

**2026-12-18, review 2: `tf-provider-pinning` now requires 3.6.x**

- Replaces the **Deviation** above (the lock held 3.9.1). The `lockfile` criterion now wants the constraint `~> 3.6` and a locked 3.6.x, as the spec says: `init` without `-upgrade` keeps the version already locked.
- The starting lock file holds random 3.6.3 (`constraints = ">= 3.0.0"`, one `h1:` for linux_amd64), as `init` writes it from the mirror. The sandbox mirror has only the pinned 3.9.1, so this Lab's `setup.sh` adds 3.6.3 to it from the registry (`terraform providers mirror` into the same folder keeps 3.9.1 in `index.json`; checked). The image is unchanged, so no other Lab is stale. `solution/.terraform.lock.hcl` is regenerated from `init` plus `providers lock` for both platforms.
- The **Risk** above is gone: a Learner who deletes the lock file gets 3.9.1 from the mirror, and the check says to keep 3.6.x.
- Self-test on real AWS (us-east-1, 2026-12-18): PASS, 167 s end to end, step 7 included. Afterwards `get-resources` for `Track=terraform`, the `tftrack-*` buckets, queues, tables and SSM parameters were all empty.
