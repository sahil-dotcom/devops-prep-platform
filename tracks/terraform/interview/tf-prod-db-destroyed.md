---
id: tf-prod-db-destroyed
track: terraform
level: senior
title: A pipeline destroyed the production database
fromLab: tf-lifecycle-protect
file: main.tf
---
A refactor PR renamed a resource; the pipeline auto-applied and destroyed the production database. Walk through the response and the guardrails you add. Your `main.tf` from the lifecycle Lab, with its protected table, is shown alongside.

## Key points
- Stop the pipeline, restore from backups or snapshots, then bring the restored database into state with `import`.
- Root cause: a rename without a `moved` block is planned as a destroy plus a create.
- Guardrail: `prevent_destroy = true` on stateful resources, knowing that deleting the block removes it.
- Guardrail: block any plan with a `delete` on protected types by inspecting the JSON plan, with a second approver to override.
- Guardrail: apply only reviewed saved plans; no `-auto-approve` that plans again.
- Guardrail: provider-side protection, such as `deletion_protection = true` on the database, which AWS enforces whatever Terraform plans.

## Model answer
First the incident. Stop the pipeline so nothing else applies. Restore the database from the latest automated backup or final snapshot, and get the application back. Then reconcile Terraform: the restored instance is a new object, so I bring it into state with an `import` block at the new address, and plan until it shows no changes. Only then turn the pipeline back on.

The root cause is simple. Renaming a resource changes its address. Without a `moved` block, Terraform sees one address gone and one new, and plans a destroy and a create. The plan said so, but nobody read it, because the pipeline applied automatically.

Then the guardrails, in layers, because each one alone has a gap. In the code: `prevent_destroy = true` on databases, as on the table in the Lab, where even a destroy plan failed; but it lives in the block, so a rename or a deleted block can still remove it. In AWS: `deletion_protection = true` on the instance, which makes the delete call fail whatever Terraform plans, plus a final snapshot on delete. In the pipeline: a policy check on `terraform show -json` that fails any plan with a `delete` on database types unless a second person approves, and applies only of reviewed saved plans, never `apply -auto-approve`, which plans again at apply time.

## Follow-ups
### Which Terraform feature would have made the rename safe?
A `moved` block from the old address to the new one; the plan would have shown a move and no destroy.

### Is `deletion_protection` enough on its own?
No. Someone can switch it off in the same change before the destroy; that is why the plan-level policy and the review are layers too.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://www.datacamp.com/blog/terraform-interview-questions
- https://developer.hashicorp.com/terraform/language/import
- https://developer.hashicorp.com/terraform/language/modules/develop/refactoring (rename without `moved`)
- https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle (`prevent_destroy`)
- https://developer.hashicorp.com/terraform/cli/commands/show ; https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement
- https://developer.hashicorp.com/terraform/cli/commands/apply
- https://raw.githubusercontent.com/hashicorp/terraform-provider-aws/main/website/docs/r/db_instance.html.markdown (`deletion_protection`, `final_snapshot_identifier`)
