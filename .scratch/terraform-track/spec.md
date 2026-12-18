# Spec: Terraform Track

Status: ready-for-agent (approved by the Learner on 2026-12-14 with the defaults in Decided Questions)

Source: [terraform-research.md](research/terraform-research.md) (commands, 31 Interview Questions, 12 Lab ideas, AWS account facts) and [ADR 0003: Terraform Track Labs run against a real AWS account](../../docs/adr/0003-terraform-track-on-real-aws.md). This spec only adds to the [MVP spec](../devops-trainer-mvp/spec.md): everything there still holds for this Track unless a section below says otherwise. Vocabulary follows [GLOSSARY.md](../../GLOSSARY.md). Respect ADR 0001 (one Sysbox sandbox per Attempt) and ADR 0002 (the backend holds the Docker socket).

## Problem Statement

Terraform is where senior DevOps interviews dig deepest: state, locking, drift, refactoring without destroying anything, secrets in state, and safe pipelines. Reading about it does not prepare the Learner to answer "what would you do" questions from experience. They need to break and fix real state against real cloud resources. The MVP platform is local, offline and free. LocalStack was meant to keep it that way, but since 2026-03-23 it needs an auth token for each Learner and online re-activation every 24 h (ADR 0003). So this Track runs against the Learner's own AWS sandbox account. That has to be safe: short-lived credentials, a small blast radius, free-tier services only, and nothing left running after an Attempt.

## Solution

A Terraform Track in the existing app, with 12 Labs and 31 Interview Questions across the three Levels, using the same Lab lifecycle, check contract, self-test and learning path as the Docker Track. What is new:

- **A Terraform sandbox image** with `terraform`, the AWS CLI and `jq`, and the pinned providers preloaded. The backend picks it by Track id in code.
- **Real AWS access** through a Lab role in a dedicated sandbox account. The backend assumes the role and hands the sandbox short-lived credentials. No access key is ever written to the repo or a Lab file.
- **A one-time AWS bootstrap**, itself a small Terraform configuration in the repo. It creates the Lab role, its guardrails and a budget. It creates no state bucket (2026-12-17, see "State").
- **Cleanup**: a `teardown.sh` in every Terraform Lab, run when an Attempt ends or is Reset. A tag sweep at startup removes anything still left behind.

This Track needs internet. It is the one exception to the MVP's "works offline once the mirror is warm" and "no paid cloud" rules.

## User Stories

These add to the MVP's 64 stories; those still apply.

### Setup

1. As the Learner, I want README steps that take me from an AWS account to a working Track: create a sandbox account on the Paid plan, set up an IAM Identity Center profile, apply the bootstrap once with admin rights, and set the sandbox account id and profile in `.env`. That way I set up AWS once and never handle access keys.
2. As the Learner, I want the bootstrap to be Terraform I can read and apply myself, so that I can see exactly what my account gives the app.
3. As the Learner, I want the app to refuse to start a Terraform Attempt if the assumed role is not in the sandbox account named in `.env`, so that a wrong profile can never touch another account.
4. As the Learner, I want a clear message when my AWS sign-in has expired ("run `aws sso login --profile <name>`"), instead of a failed setup, so that I know the fix.
5. As the Learner, I want the Terraform Track page to say it needs internet and my AWS sandbox account, so that I am not surprised offline.

### Working in a Lab

6. As the Learner, I want `terraform` and `aws` to just work in the terminal, with credentials that stay valid for as long as I work, so that I never paste keys.
7. As the Learner, I want every resource my Lab creates tagged with the Track and my Attempt, without writing tag code, so that cleanup can always find it.
8. As the Learner, I want my Terraform state to survive leaving a Lab and coming back, so that opening another Lab never orphans real resources. It stays on my machine, not in S3, so that nothing in AWS stands between Labs.
8a. As the Learner, I want a button on the Terraform Track page that creates the S3 state bucket, and one that deletes it, so that the bucket exists only while I do the three Labs that teach S3 state (`tf-remote-backend`, `tf-stale-lock`, `tf-secret-leak`).
9. As the Learner, I want `.tf` files flagged as I type (tflint, bundled ruleset), with line and column, in the same results list as other linters, so that I catch mistakes before `plan`.

### Cleanup and cost

10. As the Learner, I want each Attempt's AWS resources destroyed when it is Passed or Given up and I leave it or start a new Attempt, and before setup reruns on Reset, so that I pay nothing for finished work.
11. As the Learner, I want to be told when a teardown failed, with its log, so that I know something may still be running.
12. As the Learner, I want the app to sweep at startup anything tagged for the Track whose Attempt is not Active, including resources left by a crash or a deleted progress file, so that nothing is orphaned for long.
13. As the Learner, I want every Lab to use only services within the AWS Always Free limits, so that practising costs nothing.
14. As the Learner, I want a budget alert and a budget action that blocks the Lab role if spend passes about USD 5, so that a mistake costs at most a few dollars.

### Content and self-test

15. As the Learner, I want self-test of a Terraform Lab to also prove that teardown leaves nothing tagged with that run's Attempt id, so that no verified Lab leaks resources.
16. As the Learner, I want the Terraform Track to contain the 12 Labs and 31 Interview Questions in the syllabus below, so that it covers the most-asked Terraform interview topics from Beginner to Senior.

## Implementation Decisions

### AWS account and bootstrap
- A dedicated sandbox account on the Paid plan. Not the Free plan: it ends after 6 months, after which the account is suspended and its data erased unless upgraded (research Part 4.3).
- `tracks/terraform/bootstrap/` holds a small Terraform configuration that the Learner applies once with admin credentials. It creates:
  - the **Lab role**, trusted by the Learner's Identity Center role, maximum session 1 h;
  - its **policy**, also attached as its **permissions boundary**. It allows only S3 (buckets `tftrack-*`), DynamoDB, SQS, SNS, SSM, the Resource Groups Tagging API and `sts:GetCallerIdentity`. It is scoped by resource name (`tftrack-*`), not by tag conditions: names behave the same for every action in these services, while tag conditions differ per service and action (ticket 01). Every Lab resource is named `tftrack-*`. Everything is denied when `aws:RequestedRegion` is not the Track region, with a `NotAction` exemption for global services. There are no IAM writes (research Part 4.2);
  - a **budget** of about USD 5 with an email alert, and a budget action that attaches a deny policy to the Lab role.
- An optional SCP with the same region deny, plus denies on EC2, NAT, RDS, KMS `CreateKey` and Secrets Manager `CreateSecret`, if the account is in an Organization. It is documented in the README, not applied by the bootstrap.
- `.env` gains `AWS_PROFILE` (the Learner's base profile), `TFTRACK_ACCOUNT_ID`, `TFTRACK_REGION` (default `us-east-1`), and `TFTRACK_ROLE_ARN`. These are bootstrap outputs, not secrets. The state bucket's name is derived, not configured (see "State").

### Credentials
- The app container mounts the host's `~/.aws` read-only. The backend uses the AWS SDK for JavaScript (`@aws-sdk/client-sts` and `@aws-sdk/credential-providers`, the only new dependencies) to call `AssumeRole` on the Lab role, with session name `attempt-<AttemptId>` and 3600 s duration.
- Before using the credentials, the backend calls `GetCallerIdentity` with them and refuses if the account is not `TFTRACK_ACCOUNT_ID` (story 3). An expired base sign-in maps to the story 4 message.
- Credentials go into the sandbox as the file `/root/.aws/credentials` (mode 600), not as environment variables. A role assumed from an Identity Center session is chained, so it lasts at most 1 h, and a running shell's environment cannot be refreshed. The backend rewrites the file before setup, Check and teardown, and every 45 min while the sandbox exists. The file lives only in the throwaway sandbox. It is never an editor file and never in a saved copy.
- Per-Attempt environment, set on every exec (terminal, setup, check, teardown):
  - `AWS_REGION`;
  - `TF_VAR_attempt`, `TF_VAR_account_id`, `TF_VAR_state_bucket` (the derived name, set whether or not the bucket exists);
  - `TF_AWS_DEFAULT_TAGS_Track=terraform` and `TF_AWS_DEFAULT_TAGS_AttemptId=<AttemptId>`;
  - `TF_IN_AUTOMATION=1` for scripts only.
- **AttemptId** is `<install id>-<attempt row id>`. The install id is a random value stored in SQLite when the file is created, so deleting the progress file never makes a new Attempt reuse an old state key or tag.

### Terraform sandbox image
- `tracks/terraform/sandbox/Dockerfile` builds `FROM` the same `docker:dind` image. The create path, the Sysbox runtime and the wait for the engine stay unchanged. It adds:
  - `terraform` 1.17.3, AWS CLI v2 and `jq`;
  - the pinned providers (`hashicorp/aws`, `hashicorp/random`) as a filesystem mirror, with a CLI config that installs from it first and falls back to the registry.

  Each Lab ships its `.terraform.lock.hcl`, so `init` is fast and deterministic.
- The backend builds the image when it is missing, the same way it pulls `docker:dind` today. The image is chosen in code by Track id: content still never names an image, and the sandbox options stay fixed in code. Memory 1 GB and 1 CPU are unchanged.
- Sandboxes stay on `labnet`, an ordinary bridge with outbound internet.

### Lab folder and script contract (additions)
- A Terraform Lab folder adds `teardown.sh`. The Lab loader requires it for Labs in the `terraform` Track. `lab.yaml` gains one optional field, `stateBucket: true`, for the three Labs that use the state bucket.
- `teardown.sh` is streamed in and run like `setup.sh`: as root, in `/lab`, with a 180 s timeout. Its default body runs `terraform destroy -auto-approve -input=false` in each root, then, for a Lab that uses the state bucket, deletes every version of the Attempt's state objects. Labs that leave resources outside state on purpose (L8, L9) also delete them by tag. It must succeed when nothing exists.
  - Exception: `tf-stale-lock`'s teardown deletes its queues with the AWS CLI instead of `terraform destroy`, then its state versions. Its state may be locked by the Learner's broken run, and `destroy` of two SQS queues took about 130 s of the fixed 180 s budget (ticket 12).
- **When teardown runs:**
  - before setup reruns on Reset;
  - before the sandbox is destroyed when a Passed or Gave up Attempt is left or replaced by a new Attempt.

  Leaving an Active Attempt does not tear down: its resources wait for the Learner's return. They cost nothing within the free limits, and their state is saved with the Attempt's files (see "State").
- **Teardown failures** are recorded on the Attempt, shown with their log in the results column, and written to the startup log. They never change Passed or Gave up.
- **Startup sweep:** `tracks/terraform/sweep.sh` runs in a Terraform sandbox. It calls `GetResources` for `Track=terraform`, deletes every resource whose `AttemptId` is not an Active or Starting Attempt in this database, and, when the state bucket exists, removes the matching `attempts/<AttemptId>/` state keys with all versions. Starting Attempts are kept because the Learner returns to them after a failed or refused setup (approved 2026-12-17). It never touches `selftest-*` AttemptIds (self-test's step 7 cleans those up) or resources with no or an empty `AttemptId` tag. After it succeeds, the swept Attempts' teardown failures are cleared. It runs only when the Track has Labs and credentials are configured. It logs what it deleted.
- Setup must be idempotent, because it reruns on return to an Active Attempt. On first run it writes a `suffix` (AttemptId plus 4 random hex characters) into `terraform.auto.tfvars`, so a Reset never reuses a name. SQS refuses a deleted queue's name for 60 s.
- Labs use local state by default (see "State"): no `backend.tf`, and `setup.sh` runs a plain `terraform init`. The three state-bucket Labs mark themselves with `stateBucket: true` in `lab.yaml`. L10 and L11 ship a `backend.tf` that is not an editor file, and their `setup.sh` runs `terraform init -backend-config=bucket=$TF_VAR_state_bucket -backend-config=key=attempts/$TF_VAR_attempt/terraform.tfstate`, with `use_lockfile = true`. L7 starts on local state and the Learner writes the backend.

### State (changed 2026-12-17: the Learner does not want a standing S3 bucket)
- **Local state** for every Lab except the three below. `terraform.tfstate` stays in the Attempt's `/lab`. Every `terraform.tfstate` under `/lab` is saved with the Attempt's copies, like the editor files, and put back before `setup.sh` reruns when the sandbox is rebuilt. It is never an editor file. Teardown runs while the sandbox still holds it.
- **The state bucket** `tftrack-state-<account>-<region>` is used only by `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak`. The bootstrap does not create it. The Terraform Track page has **Create state bucket** and **Delete state bucket** buttons:
  - Create runs the AWS CLI in a throwaway Terraform sandbox with Lab-role credentials, like the sweep: the bucket, versioning, and the tag `Project=tftrack-state` (never `AttemptId`, so the sweep never matches it). It succeeds when the bucket already exists.
  - Delete is refused while one of those three Labs has an Active or Starting Attempt, or has a sandbox (any Attempt not yet left: leaving runs its teardown, which needs the state in the bucket). Otherwise it deletes every object version and delete marker, then the bucket.
  - The app records in SQLite whether it created the bucket, so the page needs no AWS call to show which button applies. The buttons themselves check AWS.
- Opening one of the three Labs while the bucket does not exist is refused (409) with "Create the state bucket on the Terraform Track page first". Its Lab page says why.
- The Lab role keeps `s3:*` on `tftrack-*` buckets, so it can create and delete the bucket. The bootstrap's deny on deleting the state bucket goes.

### Checks
- Same `Result` lines and `r()` helper as the Docker Track. The shared helpers are in research Part 3.0:
  - `plan -detailed-exitcode`;
  - `show -json` (`resource_changes`, `previous_address`, `importing`, actions);
  - `state list` and `state show -json`;
  - AWS CLI reads;
  - `retry` for up to about 15 s, for eventual consistency.
- A check never applies for the Learner. It uses `-lock=false` only where locking is not under test.
- Labs use only S3, SQS, SNS, SSM standard parameters, and DynamoDB with provisioned 1/1 capacity. Never Secrets Manager, customer-managed KMS keys, DynamoDB on-demand, EC2, NAT, RDS or IAM writes.
- Bucket names: `tftrack-<name>-<suffix>-<account>-<region>-an` in the account regional namespace, or `bucket_prefix = "tftrack-<name>-"` if the pinned provider lacks `bucket_namespace`.

### Self-test (additions)
- It needs the configured AWS credentials. Without them, Terraform Labs are skipped with a message, not failed.
- A stateBucket Lab is also skipped while the state bucket does not exist: self-test never creates it. Any other refusal (wrong account, expired or invalid sign-in) fails the Lab with the reason, so the run exits 1. The summary line counts the skipped Labs.
- Each run uses a fresh AttemptId (`selftest-<random>`).
- **Step 7, after step 5:** run `teardown.sh`. It must exit 0, and then `GetResources` for that AttemptId must return nothing, after a 15 s retry window. Failing step 7 fails the Lab.
- The content hash also covers `teardown.sh`, `tracks/terraform/sandbox/` and `sweep.sh`. A change to the image definition makes every Terraform Lab stale.

### Validation as you type
- tflint with only its bundled Terraform ruleset (about 60 ms warm) for `.tf` files, as a static binary in the app image, called like hadolint. Its JSON issues map to `Result` lines.
- No `terraform validate` while typing: with the AWS provider it takes about 3 s and would need the provider in the app image. The Learner runs it in the terminal, and checks use it.
- Monaco's built-in HCL syntax highlighting. No HCL language server.

### Terraform Track syllabus

Order within each Level as listed. Details for every Lab (scenario, starting files, setup, checks, cleanup, cost) are in research Part 3.

| Level | Lab (id) | Kind | Check confirms |
|---|---|---|---|
| Beginner | Create a versioned, tagged bucket (`tf-first-bucket`) | lab | state holds the bucket and its versioning resource; AWS agrees; empty plan |
| Beginner | Make the configuration validate (`tf-fix-validate`) | break-and-fix | `fmt -check` and `validate` pass; the plan creates exactly the queue and the table; nothing applied |
| Beginner | Pin the provider and lock it for two platforms (`tf-provider-pinning`) | lab | constraint `~> 3.6`; the lock file has a 3.6.x version with hashes for both platforms; `init -lockfile=readonly` succeeds |
| Intermediate | Adopt a bucket made with the AWS CLI (`tf-import-bucket`) | lab | the bucket is in state via an `import` block, not recreated; business tags unchanged; empty plan |
| Intermediate | Refactor with zero destroys (`tf-count-to-for-each`) | lab | `q["orders"]` and `q["refunds"]` in state; the original queues survive (same `CreatedTimestamp`); empty plan |
| Intermediate | Detect and reconcile drift (`tf-drift`) | break-and-fix | code and AWS agree on queue retention; tags restored; empty plan |
| Intermediate | Move local state to S3 with native locking (`tf-remote-backend`) | lab | remote state holds both resources with the original lineage; local state gone; empty plan |
| Senior | Stop managing a bucket without deleting it (`tf-removed-handoff`) | lab | bucket and object still exist; bucket not in state; queue untouched; empty plan |
| Senior | Protect the table, replace the queue without a gap (`tf-lifecycle-protect`) | lab | a destroy plan is rejected because of the table; a rename plans create, then delete, for the queue |
| Senior | Clear a dead runner's lock and finish its work (`tf-stale-lock`) | break-and-fix | no lock object; both queues in state; the original DLQ kept; empty plan |
| Senior | Get the password out of state (`tf-secret-leak`) | break-and-fix | the SSM parameter holds a rotated value that appears nowhere in state or outputs; empty plan |
| Senior | Write `terraform test` for a module (`tf-write-a-test`) | lab | tests pass, include each kind of run, fail when the module is broken, and leave nothing behind |

Interview Questions: all 31 from research Part 2 (8 Beginner, 12 Intermediate, 11 Senior). The Key points and sources are there. Model answers are still to be written. Four research ids equal Lab ids, so the questions take these ids instead:
- `tf-version-constraints` (was `tf-provider-pinning`);
- `tf-refactor-count` (was `tf-count-to-for-each`);
- `tf-console-drift` (was `tf-drift`);
- `tf-lock-after-crash` (was `tf-stale-lock`).

Links to Labs (`fromLab`; the file is chosen when the Lab is written):

| Interview Question | Linked Lab |
|---|---|
| `tf-refactor-count`, `tf-count-vs-for-each`, `tf-rename-into-module` | `tf-count-to-for-each` |
| `tf-validate-vs-plan` | `tf-fix-validate` |
| `tf-version-constraints`, `tf-lock-file` | `tf-provider-pinning` |
| `tf-sensitive-variable`, `tf-secrets-in-state` | `tf-secret-leak` |
| `tf-console-drift` | `tf-drift` |
| `tf-import-clickops` | `tf-import-bucket` |
| `tf-s3-backend`, `tf-migrate-backend` | `tf-remote-backend` |
| `tf-lifecycle`, `tf-prod-db-destroyed` | `tf-lifecycle-protect` |
| `tf-removed-block` | `tf-removed-handoff` |
| `tf-testing-modules` | `tf-write-a-test` |
| `tf-lock-after-crash` | `tf-stale-lock` |
| the other 14 | standalone |

### Build order (thin vertical slices, each working in the browser before the next)
0. **Bootstrap:** `tracks/terraform/bootstrap/`, the `.env` keys, README steps. Applied once against the sandbox account.
1. **Image and credentials:** the Terraform sandbox image and its build-if-missing step; AssumeRole, the account check, the credentials file and its refresh; the per-Attempt environment; the install id. Proof: a terminal in a Terraform sandbox runs `aws sts get-caller-identity` and gets the Lab role.
2. **One Lab end to end:** `tf-first-bucket` with setup, Check and teardown on leaving after Passed.
3. **Cleanup everywhere:** teardown on Reset and on a new Attempt; teardown failures shown; the startup sweep; self-test step 7.
4. **Editor:** tflint markers and HCL highlighting.
5. **Content, one Level at a time:** Labs passing self-test, then that Level's Interview Questions.

### Track done when
- All 12 Labs are verified, including step 7, against the sandbox account, and all 31 Interview Questions pass the structural check.
- After a full self-test run, `GetResources` for `Track=terraform` returns nothing.
- The month's AWS bill for the sandbox account is under USD 1, and the budget action never fired.
- The Learner has passed the Beginner Level and answered one Interview Question at each Level on the real app.

## Testing Decisions

- Same seams as the MVP: the HTTP and WebSocket API against a real Docker engine with Sysbox, and the self-test CLI.
- Seam 1 tests never call AWS. The AssumeRole step is a function the app takes as an option; tests pass a fake that returns fixed credentials and an account id. Tests cover:
  - the credentials file appears in the sandbox with mode 600 and is rewritten on refresh;
  - a wrong account id refuses the Attempt;
  - an expired sign-in gives the story 4 message;
  - the per-Attempt environment is present in the terminal;
  - teardown runs on Reset, and on leaving a Passed or Gave up Attempt, but not on leaving an Active one;
  - a failing teardown is shown and leaves Passed unchanged;
  - a Terraform Lab without `teardown.sh` is hidden.

  Fixture Labs use tiny shell scripts, not Terraform.
- Seam 2: the self-test CLI rejects a fixture Lab whose teardown leaves a marker the step 7 lookup finds. Here the lookup is a function the CLI takes as an option, so the test needs no AWS. Running self-test over the real Track, against the sandbox account, is the test that the content and cleanup work.
- The bootstrap is tested by applying it to the sandbox account and running a `plan` that must be empty. Policy limits are checked in the IAM policy simulator: an EC2 call and a create in another region must be denied.

## Out of Scope

- LocalStack, Moto or any other AWS emulator (ADR 0003).
- The AWS Free plan, IAM user access keys, and any account other than the dedicated sandbox account.
- Labs that create IAM resources, or use EC2, NAT, RDS, Lambda, Secrets Manager or customer-managed KMS keys. These topics stay as Interview Questions.
- A workspaces Lab, multi-region Labs, and policy-as-code tooling (Sentinel, OPA, conftest) in Labs. Covered by Interview Questions only.
- OpenTofu as a runtime. It is covered by an Interview Question.
- `terraform validate` while typing, an HCL language server, tflint cloud rulesets, trivy and checkov.
- Tearing down Active Attempts the Learner left and never returned to. The startup sweep keeps only Active and Starting Attempts' resources, and those are free.
- A UI for the sweep: it runs at startup and logs.

## Decided Questions

Approved on 2026-12-14: each default below holds.

1. **Base credentials:** an IAM Identity Center profile, with the host `~/.aws` mounted read-only into the app container. Whether the SDK can refresh an SSO session through a read-only mount is **[unverified]**. If it cannot, the fallback is a writable `~/.aws/sso/cache` volume.
2. **Credentials as a file in the sandbox, refreshed every 45 min,** instead of environment variables. Research Part 4.1 suggested environment variables, but those cannot outlive the 1 h chained-role limit in a running shell.
3. **Region `us-east-1`.**
4. **Standalone account vs an account in an Organization.** The spec documents the SCP but does not apply it.
5. **Budget of USD 5,** with a deny action on the Lab role.
6. **Leaving an Active Attempt keeps its AWS resources.** The alternative is to tear down on every leave and recreate on return, which is slower but leaves nothing running.
7. **Local state, and a state bucket only on demand** (decided 2026-12-17, replacing "the bootstrap creates the state bucket"). The Learner does not want a standing S3 bucket. Labs keep state in the sandbox, saved with the Attempt's copies; the three Labs that teach S3 state use a bucket the Learner creates and deletes from the Terraform Track page. Alternative considered: each of those Labs' `setup.sh` creates its own bucket and `teardown.sh` deletes it, with no buttons. The Learner chose the buttons.

## Further Notes

- Still **[unverified]** from the research, to settle while building:
  - AWS CLI v2 on the Alpine-based `docker:dind`;
  - ~~`bucket_namespace` in the pinned AWS provider~~: settled 2026-12-17 (ticket 06). Provider 6.75.0 has it, and the Lab role creates buckets with it;
  - ~~whether `terraform console` holds the S3 lock (L10's setup)~~: settled 2026-12-17 (ticket 12). It does not, so L10's setup kills a `terraform apply` waiting at its approval prompt instead;
  - ~~whether `terraform test` passes the `TF_AWS_DEFAULT_TAGS_*` variables through (L12)~~: settled 2026-12-17 (ticket 12). It does, so the test config adds no tags;
  - real `plan` and `apply` timings. Set `checkTimeoutSeconds` from the self-test measurements. `tf-first-bucket`'s are in ticket 06.

  The full list is at the bottom of the research file.
- Sandbox image size grows by about 800 MB for the AWS provider mirror. That is disk, not memory: the 1 GB sandbox limit is unchanged.
- The MVP spec's Further Notes already point here through ADR 0003.
