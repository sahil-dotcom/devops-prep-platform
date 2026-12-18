---
id: tf-policy-as-code
track: terraform
level: senior
title: Stop public buckets and unapproved deletes before apply
---
Security wants no public S3 buckets, mandatory tags and no deletes of databases without a second approver. Where do you enforce this: variable validation, preconditions, `check` blocks, Sentinel, OPA or Terraform Policy?

## Key points
- Variable `validation` blocks the run; `precondition` and `postcondition` (1.2) block the resource; `check` blocks (1.5) only warn.
- In-module conditions are written and edited by the same team, so they guard correctness, not organisation policy.
- Organisation policy runs on the plan from outside: HCP Terraform evaluates policy sets on each run.
- Without HCP: evaluate `terraform show -json tfplan` with OPA, for example deny any `resource_changes` entry with a `delete` on `aws_db_instance`.
- Terraform 1.17 made Terraform Policy GA in the CLI, with `-policies` on plan, apply and query.
- `prevent_destroy` is a last line, but deleting the resource block removes it.

## Model answer
I would split it by who owns the rule. Conditions inside the configuration belong to the module authors. A variable `validation` rejects bad input before planning, `precondition` and `postcondition` on a resource fail the run when an assumption is wrong, and `check` blocks only warn. They are great for correctness, like "this name must start with the team prefix", but the same team can edit or delete them in the same PR, so they cannot enforce security's rules.

Security's rules belong outside the code being checked, evaluated against the plan. The saved plan as JSON, from `terraform show -json tfplan`, lists every resource change with its actions and planned values. A policy engine reads that: OPA's Terraform guide runs `opa exec` over the JSON plan and walks `resource_changes`. Rules like "no bucket with public access", "every resource has the `owner` tag" and "no `delete` on `aws_db_instance`" are a few lines each. The policy repo is owned by security, the check runs in the pipeline before approval, and the delete rule can be overridable only with a second approver. On HCP Terraform the same idea is built in as policy sets, Sentinel or OPA, evaluated on each run; and since 1.17 Terraform Policy can be run from the CLI with `-policies`.

`prevent_destroy` on the database is still worth having as a last line, but it lives in the resource block, so a PR that deletes the block deletes the protection; the plan-level policy catches that case.

## Follow-ups
### When is a `check` block the right tool?
For health assertions after apply, such as an endpoint answering, where a failure should warn but not fail the run.

### Why evaluate the plan rather than the HCL?
The plan holds the resolved values and the actions after modules, variables and defaults are applied, which is what will actually happen; the HCL alone does not show a delete.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://developer.hashicorp.com/terraform/language/expressions/custom-conditions (validation, pre and postconditions, check)
- https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement
- https://developer.hashicorp.com/terraform/internals/json-format (`resource_changes`)
- https://www.openpolicyagent.org/docs/latest/terraform/ (`terraform show -json`, `opa exec`, `resource_changes`)
- https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md (Terraform Policy GA, `-policies`)
- https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle (`prevent_destroy`)
- https://developer.hashicorp.com/terraform/language/block/check
