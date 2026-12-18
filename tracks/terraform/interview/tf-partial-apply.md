---
id: tf-partial-apply
track: terraform
level: senior
title: Apply failed halfway through
---
An apply created a VPC and subnets, then failed on the NAT gateway with a quota error. What state are you in, and what do you do?

## Key points
- Terraform is not transactional: what succeeded is recorded in state and stays; nothing is rolled back.
- Do not destroy and start again; fix the cause (quota, permissions) and run `plan` again, which shows only the remainder.
- Objects created but not recorded, after a crash, show up as name clashes; adopt them with `import`.
- An object left half-created is marked tainted and planned for replacement; `-replace` forces that on purpose.
- A saved plan from before the failure is now stale and cannot be applied.

## Model answer
I am in a consistent but incomplete state. Terraform does not roll back: the VPC and subnets were created, and because Terraform writes state as each resource completes, they are recorded. The NAT gateway failed, so it does not exist and is not in state. Nothing is broken; the work is half done.

So I do not destroy everything and start over. I fix the cause, here by raising the quota or freeing an Elastic IP, and run `terraform plan` again. It shows only what is left: the NAT gateway and whatever depends on it, such as routes. Then I apply that. The plan file from before the failure cannot be reused; state has changed since, and Terraform refuses a stale saved plan.

Two cases need more care. If a resource was created but the apply failed during its setup, Terraform marks it tainted and the next plan replaces it; I check that is acceptable, or fix it and untaint. And if the process was killed rather than failing cleanly, something may exist in AWS but not in state, which shows up as "already exists" on the next apply; I adopt it with an `import` block. To make this rarer: smaller states so a failure has a small blast radius, preconditions that check inputs early, and quotas checked before big changes.

## Follow-ups
### How do you shrink this risk?
Smaller states per component, preconditions for quotas and inputs, and a lower `-parallelism` for rate-limited APIs.

### Would `-target` on the NAT gateway be the fix?
It is not needed: a normal plan already shows only the remainder. `-target` is for exceptional recovery, and routine use leads to drift.

## Sources
- Asked in: https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/rohitg00/devops-interview-questions/pull/9
- https://developer.hashicorp.com/terraform/language/expressions/custom-conditions (a failure "does not undo any actions Terraform has already taken")
- https://developer.hashicorp.com/terraform/language/import
- https://developer.hashicorp.com/terraform/cli/commands/taint (tainted objects, `-replace`)
- https://github.com/hashicorp/terraform/issues/21785 ; https://github.com/hashicorp/web-unified-docs/issues/2827 (stale saved plans)
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-parallelism`, `-target`)
