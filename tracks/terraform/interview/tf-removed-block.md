---
id: tf-removed-block
track: terraform
level: intermediate
title: Hand a resource to another team without deleting it
fromLab: tf-removed-handoff
file: main.tf
---
The networking team will now own the shared Route 53 zone that your stack created. How do you stop managing it without deleting it? Your `main.tf` from the hand-off Lab is shown alongside.

## Key points
- Delete the `resource` block and add `removed { from = aws_route53_zone.shared  lifecycle { destroy = false } }`.
- `destroy = false` forgets the object without destroying it; the default, `true`, destroys it.
- `removed` blocks came in 1.7 as the plannable replacement for `terraform state rm`.
- The `state rm` docs recommend `removed` blocks: they can remove many resources and show up in normal plan review.
- The other team then adopts it with an `import` block.
- Since 1.9, `removed` blocks can run destroy-time provisioners.

## Model answer
If I just delete the resource block, Terraform's default for an object in state but not in the configuration is to destroy it, and the next apply would delete the zone and break name resolution. What I want is for Terraform to forget it and leave it alone.

So I delete the `resource` block and put a `removed` block in its place: `removed { from = aws_route53_zone.shared  lifecycle { destroy = false } }`. The plan then says the zone will be removed from state and not destroyed, and nothing else changes; after apply it is no longer in my state, and the real zone is untouched. That is what the Lab did with the shared bucket: after apply the bucket and its object were still in AWS, and the plan was empty.

The networking team then adopts it in their own configuration with an `import` block for the same zone ID, so it is managed by exactly one state at a time. Before 1.7 this was `terraform state rm`, which edits state directly with no plan; it still works, and the docs now recommend `removed` blocks because they go through normal review and can remove many resources at once. I would leave the `removed` block in place until every environment that shares the code has applied it.

## Follow-ups
### What happens if you just delete the resource block?
The next plan destroys the real zone: that is the default for a resource that is in state but no longer in the configuration.

### What does `destroy = false` on a resource's own `lifecycle` do, in 1.16?
The same idea without a separate block: Terraform removes the object from state instead of destroying it when the resource leaves the configuration.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://developer.hashicorp.com/terraform/language/block/removed (`from`, `destroy` default)
- https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md (`removed` blocks)
- https://developer.hashicorp.com/terraform/cli/commands/state/rm (recommends `removed`)
- https://developer.hashicorp.com/terraform/language/block/import
- https://github.com/hashicorp/terraform/blob/v1.9/CHANGELOG.md (destroy-time provisioners)
- https://github.com/hashicorp/terraform/blob/v1.16/CHANGELOG.md (`lifecycle { destroy = false }`)
