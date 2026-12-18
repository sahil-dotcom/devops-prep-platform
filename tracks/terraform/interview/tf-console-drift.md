---
id: tf-console-drift
track: terraform
level: intermediate
title: Someone changed the infrastructure in the AWS console
fromLab: tf-drift
file: main.tf
---
During an incident someone changed a queue's retention and edited tags in the AWS console. How do you find out, and how do you reconcile it? Your `main.tf` from the drift Lab is shown alongside.

## Key points
- A normal plan refreshes first, so it shows the console change as an update back to the configuration (`-refresh=false` skips that).
- `terraform plan -refresh-only` shows only what changed outside Terraform; `apply -refresh-only` accepts it into state after review.
- `terraform refresh` is deprecated because it updates state with no review; with wrong credentials it could drop everything from state.
- Decide per change: keep it (write it into the code, so plan is empty) or revert it (apply the code).
- Detect on a schedule: `plan -detailed-exitcode` exits 2 when there are changes.
- `ignore_changes` is for attributes another process owns on purpose, not for hiding drift.

## Model answer
The next ordinary `terraform plan` finds it, because plan refreshes state from AWS first and then compares with the code. It would show the queue's retention and the tags being changed back to what the code says. That is the danger: whoever runs the next apply for an unrelated change silently reverts the incident fix.

To see only the outside changes I run `terraform plan -refresh-only`. It lists what differs between state and reality, without mixing in code changes. Then I decide per change with the people involved. A change we want to keep goes into the code, as in the Lab where the longer retention became `message_retention_seconds = 1209600`; then plan is empty. A change we do not want, like the debug tag, is reverted by applying the unchanged code. `apply -refresh-only` exists to accept the real values into state after review, but state then disagrees with the code until the code is updated, so I prefer fixing the code. I do not use the old `terraform refresh`: it rewrites state with no review step.

To stop this being a surprise, run a scheduled drift job: `plan -detailed-exitcode` exits 0 for no changes and 2 for changes, which can alert. `ignore_changes` is only for attributes another system manages on purpose, such as an autoscaler's desired count, not a way to make drift go quiet.

## Follow-ups
### Why might `-target` make drift worse?
Routine `-target` runs plan and apply only part of the configuration, so the rest is never compared with reality; the docs warn it can lead to undetected drift.

### Is every drift shown as an update?
No. An object deleted in the console is planned as a create, and an attribute the provider does not read back cannot be detected at all.

## Sources
- Asked in: https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://www.datacamp.com/blog/terraform-interview-questions
- https://developer.hashicorp.com/terraform/cli/commands/plan (refresh, `-refresh-only`, `-detailed-exitcode`, `-target`)
- https://developer.hashicorp.com/terraform/cli/commands/refresh
- https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle (`ignore_changes`)
