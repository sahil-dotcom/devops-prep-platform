---
id: tf-read-a-plan
track: terraform
level: beginner
title: "The plan says -/+ on a resource after a small change"
---
`terraform plan` shows `-/+ resource "aws_db_instance" "main"` with "forces replacement" after a small change. How do you read this, and what do you do before applying?

## Key points
- `plan` is the review step; save it with `-out` so apply runs exactly what was reviewed.
- `-/+` means destroy, then create; the plan marks the attribute that `# forces replacement`.
- Which attributes force replacement is decided by the provider's schema, not by Terraform core.
- `create_before_destroy` reverses the order when the replacement can exist alongside the old object.
- `prevent_destroy = true` makes Terraform reject any plan that would destroy a critical object.
- `terraform show -json tfplan` lists `resource_changes[].change.actions`, such as `["delete","create"]`, for automated checks.

## Model answer
`-/+` is a replacement: Terraform will destroy the existing database and then create a new one. For a database that means data loss unless you restore from a snapshot. The plan marks the attribute responsible with `# forces replacement`. Whether a change to an attribute can be done in place is defined by the provider in the resource schema; for example, some RDS settings cannot be changed on a running instance, so the provider declares that changing them requires a new resource.

Before applying I find out why. Often the change was not small: an engine or storage type changed, a name was edited, or a variable feeding an immutable attribute changed in another file. If the replacement is unintended, I change the code back, or find the in-place way to do it. If it is intended, I plan for it: snapshot first, and decide whether `create_before_destroy` makes sense, which only works when two copies can exist side by side.

For anything stateful I want two guardrails. `prevent_destroy = true` in `lifecycle` makes Terraform reject a plan like this outright. And in CI, the saved plan's JSON from `terraform show -json` shows the actions per resource, so a pipeline can stop on any `delete` of a database type and ask for a second approver.

## Follow-ups
### The change came from someone editing the console, not from you. What then?
That is drift. `terraform plan -refresh-only` shows what changed outside Terraform; then decide whether to put the change into code or let apply revert it.

### What does `["create","delete"]` mean in the JSON plan?
A replacement with `create_before_destroy`: the new object is created first. The default order is `["delete","create"]`.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://arvindverma021.substack.com/p/terraform-scenario-based-interview
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-out`, `-refresh-only`)
- https://github.com/hashicorp/terraform/blob/v1.1/CHANGELOG.md (replacement reasons in plans)
- https://developer.hashicorp.com/terraform/plugin/framework/resources/plan-modification (`RequiresReplace` is set in the provider's schema)
- https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle (`create_before_destroy`, `prevent_destroy`)
- https://developer.hashicorp.com/terraform/cli/commands/show
- https://developer.hashicorp.com/terraform/internals/json-format (`actions`; both orders seen on real plans in the lifecycle Lab)
