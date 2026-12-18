---
id: tf-state-in-git
track: terraform
level: beginner
title: Why not just commit the state file to Git?
---
A small team keeps `terraform.tfstate` in the Git repo so everyone has it. What goes wrong, and what should they do instead?

## Key points
- State can contain secrets, so a repo copy exposes them to everyone who can clone it.
- `sensitive = true` only redacts CLI output; the value is still in state and plan files.
- Git gives no locking, so two people can apply from different copies; a locking backend locks state for every write.
- Use a remote backend, for example S3 with `use_lockfile = true`, `encrypt = true` and versioning, and restrict who can read it.
- Move the existing state with `terraform init -migrate-state` after adding the backend block.

## Model answer
Two things go wrong. The first is secrets: state records every attribute of every resource, and some of those are passwords, keys and tokens. Marking variables `sensitive` only hides them on screen; they are still in state as plain text. Commit state and everyone with read access to the repo, and every fork and CI cache of it, can read those secrets, and they stay in Git history even after you delete the file.

The second is concurrency. Git is not a lock. Two engineers pull, both apply, and both commit a state file; one of them overwrites the other's, and now state no longer matches what exists. Forgetting to pull before applying does the same thing on your own. A backend that supports locking takes a lock for every operation that could write state, so the second run waits or fails.

Instead I would put state in an S3 backend: versioning on the bucket so any bad write can be rolled back, `encrypt = true`, `use_lockfile = true` for locking, and IAM that limits who can read and write it. Then add the `backend "s3"` block, run `terraform init -migrate-state`, check that `state list` matches, delete the file from the repo and rotate any secret that was in it.

## Follow-ups
### Is `.terraform.lock.hcl` the same kind of file?
No. The dependency lock file holds provider versions and checksums, no secrets, and it should be committed so provider changes go through review.

### The state was in Git for a year. Is deleting it enough?
No. It is still in history and in every clone, so treat every secret in it as leaked and rotate them.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://developer.hashicorp.com/terraform/language/state (secrets in state, version control)
- https://developer.hashicorp.com/terraform/language/state/sensitive-data
- https://developer.hashicorp.com/terraform/language/state/locking
- https://developer.hashicorp.com/terraform/language/backend/s3
- https://developer.hashicorp.com/terraform/cli/commands/init (`-migrate-state`)
- https://developer.hashicorp.com/terraform/language/files/dependency-lock
