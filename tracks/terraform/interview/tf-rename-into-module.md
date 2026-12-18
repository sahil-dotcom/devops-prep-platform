---
id: tf-rename-into-module
track: terraform
level: intermediate
title: Move resources into a module without downtime
fromLab: tf-count-to-for-each
file: main.tf
---
You are extracting `aws_s3_bucket.assets` and its policy into `module.assets`. How do you avoid Terraform destroying and recreating the bucket? The `moved` blocks in your `main.tf` from the zero-destroy refactor Lab are shown alongside.

## Key points
- `moved { from = aws_s3_bucket.assets  to = module.assets.aws_s3_bucket.this }`, one per resource that moves.
- A module can declare moves only for its own objects and its children's; renaming a module call is `from = module.a  to = module.b`.
- Since 1.3, moves also work across separate module packages.
- Moves between resource types only when the provider supports them (1.8); never from a `resource` to a `data` block.
- Fallback: `terraform state mv aws_s3_bucket.assets module.assets.aws_s3_bucket.this`, with `-dry-run` first.

## Model answer
To Terraform, moving the block into a module changes the resource's address from `aws_s3_bucket.assets` to `module.assets.aws_s3_bucket.this`. Without more information it plans to destroy the old address and create the new one, and for a bucket that means deleting the data. So I add a `moved` block in the calling root module for each resource that moves: the bucket, its policy and anything else: `moved { from = aws_s3_bucket.assets  to = module.assets.aws_s3_bucket.this }`.

Then `plan` should show only moves, no creates or destroys. The block has to live in the module that can see both addresses; here that is the root, because a module can only declare moves for its own objects and its children's. If I later rename the module call itself, `moved { from = module.assets  to = module.static_assets }` moves everything inside it in one go.

Two limits. A move between different resource types only works where the provider supports it, since 1.8, and a resource can never be moved into a data source. And the out-of-band fallback is `terraform state mv` with `-dry-run` first, which I would use only when I cannot ship a `moved` block, such as during an incident.

## Follow-ups
### Why prefer the block over `state mv`?
The block is reviewed in the plan, applied by CI like any other change, and repeats correctly in every environment that shares the code. `state mv` is a manual state edit per environment.

### When can you delete the `moved` blocks?
Only when every state that used the old address has applied them; for a shared module, keep them, because consumers may skip versions.

## Sources
- Asked in: https://www.datacamp.com/blog/terraform-interview-questions ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/modules/develop/refactoring (into a module, module renames, who declares moves, no resource to data)
- https://github.com/hashicorp/terraform/blob/v1.3/CHANGELOG.md (across module packages)
- https://github.com/hashicorp/terraform/blob/v1.8/CHANGELOG.md (cross-type moves)
- https://developer.hashicorp.com/terraform/cli/commands/state/mv
