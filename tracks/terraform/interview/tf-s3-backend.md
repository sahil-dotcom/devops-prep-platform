---
id: tf-s3-backend
track: terraform
level: intermediate
title: "Configure an S3 backend today: DynamoDB or not?"
fromLab: tf-remote-backend
file: backend.tf
---
You are setting up a new S3 backend in late 2026. Older blog posts all add a DynamoDB table. What do you configure, and why? Your `backend.tf` from the remote-backend Lab is shown alongside.

## Key points
- `use_lockfile = true` for S3-native locking, GA in 1.11, when the DynamoDB arguments were deprecated.
- DynamoDB locking is deprecated and will be removed in a future minor version; set both only while migrating.
- `encrypt = true` encrypts the state and lock files server side; enable bucket versioning for recovery.
- Partial configuration keeps per-environment values and credentials out of code: pass them with `-backend-config`.
- Endpoint overrides live in an `endpoints { s3 = ... }` block (1.6+); `use_path_style` replaced `force_path_style`.
- Non-default workspaces are stored under `workspace_key_prefix` (default `env:`).

## Model answer
No DynamoDB table. Since Terraform 1.10 the S3 backend can lock with S3 itself, and since 1.11 that is the supported way: `use_lockfile = true` makes Terraform write a `.tflock` object next to the state with a conditional write, so only one run can hold it. The `dynamodb_table` argument is deprecated and will be removed in a future minor version. The only reason to set both is an existing setup moving off DynamoDB: run with both for a while, then remove the table.

The rest of the block: the bucket and key, `encrypt = true` for server-side encryption of state and lock, and the region. The bucket itself is made outside this configuration, with versioning on, because versioning is how you recover from a bad write, and with IAM limiting who can read it, because state holds secrets.

I keep the environment-specific values out of the file with partial configuration. In the Lab, `backend.tf` holds only `use_lockfile = true`, and the bucket and key come from `terraform init -backend-config=bucket=... -backend-config=key=...`. The same code then works for every environment, and nothing account-specific is committed. If I ever point it at an S3-compatible endpoint, that goes in the `endpoints` block, with `use_path_style` instead of the old `force_path_style`.

## Follow-ups
### Can you use a variable for the bucket name?
No. A backend block cannot refer to input variables, locals or data sources; Terraform says "Variables not allowed". Use partial configuration with `-backend-config` instead.

### Where do workspace states go in the bucket?
Under `workspace_key_prefix`, by default `env:/<workspace>/<key>`; the default workspace uses the key itself.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md (S3 locking GA, DynamoDB deprecated)
- https://developer.hashicorp.com/terraform/language/backend/s3 (`use_lockfile`, `encrypt`, versioning, `endpoints`, `use_path_style`, `workspace_key_prefix`)
- https://developer.hashicorp.com/terraform/cli/commands/init (`-backend-config`)
- https://github.com/hashicorp/terraform/blob/v1.6/CHANGELOG.md (`endpoints`)
- https://developer.hashicorp.com/terraform/language/backend ("A backend block cannot refer to named values"; also checked with Terraform 1.17.3)
