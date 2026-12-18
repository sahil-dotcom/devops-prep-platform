---
id: tf-import-clickops
track: terraform
level: intermediate
title: Bring a hand-built AWS estate under Terraform
fromLab: tf-import-bucket
file: import.tf
---
You join a team whose S3 buckets and IAM roles were made by hand. How do you bring them under Terraform without recreating them? Your `import.tf` from the import Lab is shown alongside.

## Key points
- `import` blocks (1.5+) make import part of plan: `import { to = aws_s3_bucket.logs  id = "corp-logs" }`.
- `terraform plan -generate-config-out=generated.tf` writes HCL for import blocks that have no resource block; review and edit it.
- `for_each` on import blocks (1.7) imports many at once; `identity` can replace `id` (1.12).
- The goal is a plan that imports and changes nothing else; then the code matches reality.
- One object, one address: importing the same object into two addresses causes trouble.
- Bulk discovery: `terraform query` with `list` blocks (1.14).

## Model answer
I adopt them rather than recreate them. For each object I write an `import` block that names the address and the real ID, such as `import { to = aws_s3_bucket.logs  id = "corp-logs" }`, plus the `resource` block it goes into. Import is then part of the normal plan: `terraform plan` says how many it will import, and whether it would also change anything. I edit the resource until the plan says only "to import", with nothing to add or destroy. In the Lab the hard parts were exactly that: the same bucket name and namespace, and the business tags copied exactly, or the plan would have changed or replaced the bucket.

For many resources I let Terraform write a first draft: `plan -generate-config-out=generated.tf` writes HCL for import blocks without a resource block. It needs cleaning: it writes every attribute, and in the Lab it even wrote computed ones such as `arn` that then failed the plan. `for_each` on an import block imports a whole list from one block, and `terraform query` with `list` blocks can discover what exists in the first place.

I keep each object at exactly one address in one state; two states managing the same role will fight. And I work in small batches, applying each, so a mistake is small. Once a plan is empty after the imports, the estate is under Terraform.

## Follow-ups
### Why is the import block better for CI than `terraform import`?
The command writes state immediately, with no plan and no review. The block is planned, reviewed and applied by the pipeline like any change, and it stays in the code as a record.

### What is the import ID for a resource?
It depends on the resource type and is documented per resource in the provider docs: for a bucket it is the name, for an SQS queue the queue URL.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://www.datacamp.com/blog/terraform-interview-questions ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://github.com/hashicorp/terraform/blob/v1.5/CHANGELOG.md (import blocks, `-generate-config-out`)
- https://developer.hashicorp.com/terraform/language/block/import
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-generate-config-out`)
- https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md (`for_each` on import)
- https://github.com/hashicorp/terraform/blob/v1.12/CHANGELOG.md (`identity`)
- https://developer.hashicorp.com/terraform/cli/commands/import (one object, one address)
- https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md (`terraform query`)
