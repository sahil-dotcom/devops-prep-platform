---
id: tf-state-lost
track: terraform
level: beginner
title: Someone deleted terraform.tfstate. Why can't Terraform just work it out?
---
A teammate deleted the local `terraform.tfstate` for a small project and says Terraform will rediscover everything on the next plan. What actually happens, and why does Terraform keep state at all?

## Key points
- State binds each real object to a resource address in the configuration, and keeps metadata and cached attributes.
- With no state there is no binding, so the next plan proposes to create every resource again: creates fail on name clashes or make duplicates.
- Local state keeps the previous version in `terraform.tfstate.backup`, the first thing to restore from.
- Recovery is adoption, not recreation: `import` blocks or `terraform import` bind the existing objects again.
- Prevention: a remote backend with bucket versioning, which the S3 backend docs highly recommend for recovery.

## Model answer
Terraform cannot work it out, because the configuration only says what should exist, not which real object is which. State is the record that binds `aws_s3_bucket.logs` to the bucket with a given name or ID, plus metadata such as dependencies and a cache of attributes so that plans are fast. Delete it and every resource in the configuration is unbound. The next plan proposes to create all of them. For things with unique names, such as S3 buckets or IAM roles, the apply fails with "already exists"; for things without unique names it quietly makes duplicates, and the originals are now unmanaged.

So first I stop anyone applying. Then I look for a copy: local state writes `terraform.tfstate.backup` on every change, which is usually one step behind, and maybe someone else has a copy. If there is nothing, I adopt the existing objects back: an `import` block per resource with the real ID, run `plan`, and keep going until the plan shows only imports and no creates.

The real fix is not to keep state on a laptop. A remote backend such as S3 with bucket versioning on means a lost or bad state is a restore of an earlier version, and locking stops two people writing it at once.

## Follow-ups
### Does `terraform plan -refresh-only` rebuild lost state?
No. Refresh reads the real objects that are already bound in state and updates their attributes. It cannot discover objects that state no longer knows about.

### Which resources are most dangerous to lose state for?
Ones without a unique name, such as security group rules or instances, because Terraform will happily make second copies instead of failing on a clash.

## Sources
- Asked in: https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/state (bindings, metadata, backup file)
- https://developer.hashicorp.com/terraform/cli/commands/state/rm (an unbound object is planned as a create)
- https://developer.hashicorp.com/terraform/language/import (adoption)
- https://developer.hashicorp.com/terraform/language/backend/s3 (bucket versioning)
- https://developer.hashicorp.com/terraform/cli/commands/plan (refresh-only mode)
