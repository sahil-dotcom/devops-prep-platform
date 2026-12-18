---
id: tf-state-corruption
track: terraform
level: senior
title: The remote state is corrupted or was overwritten
---
After a botched manual `state push`, the plan wants to recreate half of production. How do you recover, and what stops this happening again?

## Key points
- Stop all applies first (pause the pipelines); do not try to fix it by applying.
- Restore a known-good version: S3 bucket versioning is the recommended recovery path.
- `state push` normally refuses a different lineage or a lower serial than the remote; `-force` disables both checks.
- Inspect with `state pull` and `state list` before pushing anything back.
- Never hand-edit state JSON; use `terraform state` subcommands or `moved`, `removed` and `import` blocks.
- Validate with `plan -detailed-exitcode`: exit 0 means code, state and reality agree.
- Restrict who can write state, and take manual `push` out of runbooks.

## Model answer
The real infrastructure is fine; the state is wrong. The worst thing now is an apply, because it would act on the wrong state and really recreate half of production. So first I stop every pipeline and tell people not to run Terraform against this state.

Then I find the last good version. With versioning on the state bucket, every write is kept: I list the versions of the state object, look at the ones from before the push with `aws s3api get-object --version-id`, and check them, comparing `state list` and the serial with what I expect. Restoring is copying that version back as the current one, or pushing it with `terraform state push`. I do not reach for `-force`: push normally refuses a state with a different lineage or a lower serial than the remote, and that check is probably what was bypassed to cause this.

Then I prove it: `terraform plan -detailed-exitcode` should exit 0, or show only changes I can explain, before pipelines are turned back on. If no good version exists, I rebuild by importing objects into a fresh state, a block at a time. Afterwards: versioning is mandatory on every state bucket, only the CI role can write state, `state push` leaves the runbooks, and state changes are done with `moved`, `removed` and `import` blocks that go through review, never by editing the JSON.

## Follow-ups
### What are lineage and serial?
Lineage identifies one state's history and is set when the state is created; serial goes up on every write. A different lineage suggests a completely different state, and a lower serial an older one.

### How would you notice this sooner?
A scheduled `plan -detailed-exitcode` alerts on unexpected changes, and alerting on state writes by anything other than the CI role catches manual pushes.

## Sources
- Asked in: https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://discuss.hashicorp.com/t/error-writing-state-file-error-uploading-state-409-conflict/69224
- https://developer.hashicorp.com/terraform/language/backend/s3 (versioning for recovery)
- https://developer.hashicorp.com/terraform/cli/commands/state/push (lineage, serial, `-force`)
- https://developer.hashicorp.com/terraform/cli/commands/state/pull
- https://developer.hashicorp.com/terraform/cli/commands/state/list
- https://developer.hashicorp.com/terraform/language/state (do not edit state by hand)
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-detailed-exitcode`)
