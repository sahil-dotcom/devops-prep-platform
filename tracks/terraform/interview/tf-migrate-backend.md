---
id: tf-migrate-backend
track: terraform
level: intermediate
title: Move local state to S3 without losing anything
fromLab: tf-remote-backend
file: backend.tf
---
A project has grown up on local state. Walk through moving it to an S3 backend safely. Your `backend.tf` from the remote-backend Lab is shown alongside.

## Key points
- Back up first: `terraform state pull > backup.tfstate`.
- Create the bucket, with versioning on, outside this configuration; then add the `backend "s3"` block.
- `terraform init -migrate-state` copies the state to the new backend; `-force-copy` answers yes in scripts.
- `-reconfigure` is the opposite: it ignores the old backend and copies nothing, a classic way to "lose" state.
- Verify: `state list` matches the backup and `plan -detailed-exitcode` exits 0.
- Then remove the local `terraform.tfstate` and its backup, so nobody applies from a stale copy.

## Model answer
First a backup: `terraform state pull > backup.tfstate`, kept somewhere safe. Then the bucket, created outside this configuration so the state does not manage its own storage, with versioning on and access limited. Then I add the backend block, here `backend "s3"` with `use_lockfile = true`, and the bucket and key either written in or passed with `-backend-config`.

The move itself is `terraform init -migrate-state`. Terraform notices the backend changed, asks whether to copy the existing state, and writes it to S3; `-force-copy` answers yes in a script. The flag to avoid is `-reconfigure`: it means "forget the old backend", so it starts with an empty state in S3, and the next plan wants to create everything again.

Then I check before deleting anything. `terraform state list` now reads from S3 and must list the same resources as the backup, and `terraform plan` should say no changes. In the Lab, Terraform 1.17.3 left the local `terraform.tfstate` empty and kept `terraform.tfstate.backup` with the old state; I deleted both, because a stale local copy is something someone could apply from. One surprise from the Lab: the migrated S3 state had a new lineage, so I check the resources and the plan, not the lineage.

## Follow-ups
### What does `state push` refuse to do?
Push a state with a different lineage, or a lower serial, than the one at the destination, unless forced with `-force`, which is not recommended.

### What if two people still have the old local state?
They must run `terraform init` to pick up the new backend; until they do, their applies use their stale local file, which is why the old file should be removed from every working copy.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/cli/commands/state/pull
- https://developer.hashicorp.com/terraform/language/backend/s3
- https://developer.hashicorp.com/terraform/cli/commands/init (`-migrate-state`, `-force-copy`, `-reconfigure`)
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-detailed-exitcode`)
- https://developer.hashicorp.com/terraform/cli/commands/state/push (lineage and serial)
- Empty local file, kept backup and new lineage: measured in the remote-backend Lab with Terraform 1.17.3
