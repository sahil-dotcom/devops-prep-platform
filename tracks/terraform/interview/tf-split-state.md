---
id: tf-split-state
track: terraform
level: senior
title: Plans take 20 minutes and hit API rate limits
---
One root module manages 3,000 resources for networking, data and apps. Plans take 20 minutes, hit rate limits and every change is high risk. What do you do?

## Key points
- Split along architectural boundaries into separate root configurations, each with its own backend and state.
- Share values between them explicitly, for example through SSM parameters with paired resources and data sources, rather than `terraform_remote_state`, which needs read access to the whole state.
- Move resources between states without recreating them: `removed { lifecycle { destroy = false } }` in the old one, `import` in the new one.
- Short-term relief: `-parallelism=n` (default 10), `-refresh=false` when safe, and `-minimal-refresh` (1.17).
- `-target` is for exceptional recovery, not a routine way to make plans faster.

## Model answer
The size is the problem: every plan refreshes 3,000 objects, so it is slow and hits rate limits, and every change carries the risk of everything else in the same state. The fix is to split it into several root configurations along architectural lines: networking, shared data stores, and each application. Each gets its own backend and state, its own pipeline, and its own permissions, so an app deploy cannot touch the VPC.

The pieces still need to talk. The network stack publishes what others need, such as VPC and subnet IDs, and the app stacks read it. I prefer publishing those values explicitly, for example as SSM parameters written by one stack and read with a data source by the others, over `terraform_remote_state`: remote state needs read access to the whole state snapshot, which may hold secrets, while a parameter can have its own access control.

The migration does not recreate anything. For each resource that moves, the old configuration gets a `removed` block with `destroy = false`, so it forgets the object, and the new configuration gets an `import` block for it. I do it one component at a time, with an empty plan on both sides before the next. While that is in progress, `-parallelism` lowers the API rate, and `-refresh=false` or the new `-minimal-refresh` make plans faster, both accepting that drift may go unnoticed. Routine `-target` is not a fix: the docs reserve it for exceptional cases, and it hides drift.

## Follow-ups
### What is the cost of splitting?
Dependencies across states and ordering across pipelines: the outputs one stack publishes become an interface other stacks rely on, which must be changed carefully.

### How do you choose the boundaries?
By rate of change and ownership: things that change together and belong to one team share a state; slow, shared foundations like networking get their own.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://developer.hashicorp.com/terraform/cli/workspaces (separate configurations per component)
- https://developer.hashicorp.com/terraform/language/state/remote-state-data (publish data explicitly; remote state needs the whole snapshot)
- https://developer.hashicorp.com/terraform/language/block/removed
- https://developer.hashicorp.com/terraform/language/block/import
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-parallelism`, `-refresh=false`, `-target`)
- https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md (`-minimal-refresh`)
