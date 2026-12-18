---
id: tf-refactor-count
track: terraform
level: intermediate
title: Refactor count to for_each with zero destroys
fromLab: tf-count-to-for-each
file: main.tf
---
You want to move 12 production subnets from `count` to `for_each` keyed by AZ name. How do you do it without destroying anything, and how do you prove it? Your `main.tf` from the zero-destroy refactor Lab is shown alongside.

## Key points
- `moved` blocks (1.1+) map old addresses to new ones, including index to key: `from = aws_subnet.s[0]`, `to = aws_subnet.s["eu-west-1a"]`.
- The plan shows the moves; success is a plan with moves and no create or destroy.
- Prove it with `plan -detailed-exitcode` (exit 0 after apply) or by checking `show -json` for no `delete` action.
- Keep the `moved` blocks; removing one later breaks anyone who has not applied it yet.
- `terraform state mv` does the same out of band, with no plan review.
- `moved` takes static addresses only: there is no `for_each` in a `moved` block, so write one block per instance.

## Model answer
The subnets themselves do not change, only their addresses: `aws_subnet.s[0]` must become `aws_subnet.s["eu-west-1a"]` and so on. Without telling Terraform, it sees 12 indexed instances that are no longer in the configuration and 12 keyed ones that are not in state, and plans 12 destroys and 12 creates. A `moved` block tells it they are the same objects: `moved { from = aws_subnet.s[0]  to = aws_subnet.s["eu-west-1a"] }`, one per subnet.

I change `count` to `for_each` over the AZ names, add the 12 `moved` blocks, and run `plan`. A correct refactor shows each subnet "has moved to" its new address and nothing to add, change or destroy. If any subnet still shows a replace, the mapping is wrong for that one, and I fix it before going on. In CI I would also check the JSON plan for any `delete` action and fail the job if there is one. After apply, `plan -detailed-exitcode` returning 0 proves state and code agree.

The `moved` blocks stay in the code. Another environment, or a module consumer, may not have applied this change yet, and removing the blocks would turn their plan back into destroys. `terraform state mv` reaches the same state, but by editing state directly with no plan and no review, and it has to be repeated by hand in every environment, so it is a fallback.

## Follow-ups
### Can you generate the 12 `moved` blocks with `for_each`?
No. A `moved` block has no `for_each`, and `from` and `to` must be static references with constant keys. Write them out, or generate the file with a script.

### How did the Lab prove the queues survived?
Each kept queue had the same `CreatedTimestamp` in AWS before and after, so it was the same queue, not a recreated one.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://developer.hashicorp.com/terraform/language/modules/develop/refactoring (`moved`, plan shows moves, keep the blocks)
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-detailed-exitcode`)
- https://developer.hashicorp.com/terraform/internals/json-format
- https://developer.hashicorp.com/terraform/cli/commands/state/mv
- No `for_each` in `moved`: checked with Terraform 1.17.3, which rejects it with "An argument named "for_each" is not expected here" and "A single static variable reference is required"
