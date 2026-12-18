---
id: tf-version-constraints
track: terraform
level: beginner
title: A new AWS provider major version broke Monday's plan
fromLab: tf-provider-pinning
file: versions.tf
---
Nobody changed the code, but Monday's CI plan fails because a new AWS provider major version was released. How do you pin providers, and who should pin what? Your `versions.tf` from the provider-pinning Lab is shown alongside.

## Key points
- Declare each provider in `required_providers` with a `version` constraint.
- Reusable modules declare a minimum (`>=`); the root module caps the maximum, for example `~> 6.0`, which lets only the rightmost given number grow.
- The committed lock file makes `init` reuse the recorded version even when a newer one matches; without it CI picks the newest.
- Upgrades become deliberate: `init -upgrade` on a branch, then review the lock-file diff and the plan.
- Pin the Terraform CLI too with `required_version`; a mismatched CLI errors and exits without taking actions.

## Model answer
The plan broke because nothing pinned the provider. Without a constraint, or with only `>=`, and without a committed lock file, every fresh CI `init` downloads the newest AWS provider, and a major version is allowed to remove or rename arguments.

The fix has two layers. In the root module, `required_providers` gets a constraint with an upper bound: `version = "~> 6.0"` allows 6.x but never 7.0, because `~>` lets only the rightmost number given grow; in the Lab, `~> 3.6` allows 3.6 to 3.x. Reusable modules do the opposite and declare only the minimum they need, `>= 6.0`, because the root decides the maximum for all of its modules at once. Then the lock file pins the exact version: commit `.terraform.lock.hcl`, and `init` keeps using the recorded version even when newer ones match.

With that, upgrades become a change someone makes on purpose: a branch, `terraform init -upgrade`, a review of the lock-file diff and of the plan, then merge. I would also pin the CLI with `required_version`, as the Lab's `~> 1.17.0`; a different Terraform version then stops with an error before doing anything, instead of, say, upgrading the state format under everyone.

## Follow-ups
### Why not `~>` in a shared module?
It forces every consumer to move in lockstep: a root that wants 6.x cannot use a module capped at 5.x. Give a minimum and let the root set the maximum.

### What does `~> 6.75.0` allow, compared with `~> 6.75`?
`~> 6.75.0` allows only 6.75.x patch releases; `~> 6.75` allows 6.75 and any later 6.x.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://developer.hashicorp.com/terraform/language/providers/requirements (`required_providers`, `~>`, modules declare minimums)
- https://developer.hashicorp.com/terraform/language/files/dependency-lock
- https://developer.hashicorp.com/terraform/cli/commands/init (`-upgrade`)
- https://developer.hashicorp.com/terraform/language/block/terraform (`required_version`: "Terraform prints an error and exits without taking actions")
