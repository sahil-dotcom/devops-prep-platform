---
id: tf-secrets-in-state
track: terraform
level: senior
title: Security found plain-text DB passwords in state
fromLab: tf-secret-leak
file: main.tf
---
A security review finds the RDS master password in plain text in your state files and in CI plan artifacts. What do you do now and long term? Your `main.tf` from the secret-leak Lab is shown alongside.

## Key points
- Treat it as an incident: rotate the password, then restrict and audit who can read the state bucket and CI artifacts.
- `sensitive` only redacts output; state and plan files still hold the value.
- Saved plan files contain sensitive values in clear text, so protect or encrypt plan artifacts.
- Keep secrets out of state: `ephemeral` resources and variables (1.10) are never stored, and write-only `_wo` arguments (1.11) send values without saving them.
- Or let the service own the secret: `manage_master_user_password = true` has RDS keep the master password in Secrets Manager.
- Encrypt state at rest (`encrypt = true` on S3); the old state versions still hold the secret, so delete them.

## Model answer
First, this is a leak, so I treat it as one. Rotate the password now, because anyone who could read the state bucket or download a plan artifact may have it. Then look at who could and did read them: the bucket policy, the IAM roles with `s3:GetObject` on it, CloudTrail data events if they are on, and CI artifact retention. Delete old plan artifacts. And remember the state bucket is versioned: every old state version still holds the old password, so those versions must go too, as in the Lab, where teardown deleted every version under the Attempt's prefix.

Long term, the password must stop going into state at all. `sensitive = true` does not do that; it only hides values on screen. Two ways work. Let AWS own it: `manage_master_user_password = true` on `aws_db_instance` makes RDS generate the password and keep it in Secrets Manager, so Terraform never sees it, and applications read it from there. Or keep Terraform generating it but never storing it: an `ephemeral` resource for the value and a write-only argument to pass it, `password_wo` with `password_wo_version` on the database, as the Lab did with `value_wo` on an SSM parameter. Raising the version number rotates it.

Finally, defence in depth for whatever is left in state: `encrypt = true` on the backend, versioning with a lifecycle rule for old versions, read access only for the CI role, and plan files treated as secrets, stored encrypted and deleted after apply.

## Follow-ups
### Does `terraform output -json` hide it?
No. `-json` and `-raw` print sensitive outputs in plain text; only `ephemeral` outputs are left out.

### Why does the provider docs page warn about `password`?
The `password` argument "will be stored in the state file". `password_wo` and `manage_master_user_password` are the documented ways around that.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://www.datacamp.com/blog/terraform-interview-questions ; https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/state (state can contain secrets)
- https://developer.hashicorp.com/terraform/language/state/sensitive-data (sensitive, ephemeral, write-only)
- https://developer.hashicorp.com/terraform/cli/commands/plan ; https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform (plan files)
- https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md (write-only attributes)
- https://raw.githubusercontent.com/hashicorp/terraform-provider-aws/main/website/docs/r/db_instance.html.markdown (`manage_master_user_password`, `password`, `password_wo`)
- https://developer.hashicorp.com/terraform/language/backend/s3 (`encrypt`)
- https://developer.hashicorp.com/terraform/cli/commands/output
