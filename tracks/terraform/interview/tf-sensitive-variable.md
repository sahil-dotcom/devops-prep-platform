---
id: tf-sensitive-variable
track: terraform
level: beginner
title: You marked the password sensitive. Is it safe now?
fromLab: tf-secret-leak
file: outputs.tf
---
A module takes `db_password` with `sensitive = true` and outputs it marked `sensitive`, like the `outputs.tf` from the secret-leak Lab shown alongside. A reviewer says the secret is now protected. Is it?

## Key points
- `sensitive` redacts values in CLI output only.
- The values are still stored in state, and in saved plan files, in plain text.
- `terraform output -json` and `-raw` print sensitive values in plain text, and so does `terraform show -json`.
- Setting the value with a `TF_VAR_` environment variable changes nothing: it sets the same variable, and whatever a resource stores lands in state.
- To keep it out of state: `ephemeral` values (1.10+) into write-only `_wo` arguments (1.11+), or let the service generate and store the secret.

## Model answer
No. `sensitive = true` is a display setting. It stops Terraform printing the value in plan and apply output, and it spreads to expressions that use the value, so you see `(sensitive value)`. But the value is still recorded wherever Terraform records values: in state and in any saved plan file, both in plain text. Anyone who can read the state bucket or the CI plan artifact can read the password. In the Lab, `terraform state pull | grep` found it in three places: the `random_password` resource, the parameter and the output.

It is also easy to print on purpose. `terraform output -json` and `terraform output -raw` show sensitive outputs in clear text, as does `terraform show -json`. And passing the password as `TF_VAR_db_password` from a CI secret does not help: that is just another way to set the variable, and once a resource argument holds it, it is in state.

To actually keep it out, the value must never be stored: generate it as an `ephemeral` resource or pass it as an ephemeral variable, and hand it to a write-only argument such as `value_wo` on `aws_ssm_parameter`, which the provider sends to AWS and never saves. Or do not let Terraform see it at all, for example let RDS manage the master password in Secrets Manager. And whatever else you do, protect the state and plan files as secrets.

## Follow-ups
### Can a sensitive value drive `for_each`?
No. Sensitive values cannot be used as `for_each` arguments, because the instance keys would reveal them in addresses and output.

### What is `value_wo_version` for?
A write-only value is not in state, so Terraform cannot see that it changed. Raising the version number tells it to send the value again, which is how you rotate it.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md ; https://www.datacamp.com/blog/terraform-interview-questions
- https://developer.hashicorp.com/terraform/language/state/sensitive-data (output only, still in state; ephemeral and write-only)
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-out` plan files hold sensitive values)
- https://developer.hashicorp.com/terraform/cli/commands/output (`-json`, `-raw`)
- https://developer.hashicorp.com/terraform/cli/commands/show
- https://developer.hashicorp.com/terraform/language/values/variables (`TF_VAR_` sets the variable; "Terraform still stores the values of sensitive variables in your state"; also checked with Terraform 1.17.3)
- https://developer.hashicorp.com/terraform/language/meta-arguments/for_each (no sensitive values)
