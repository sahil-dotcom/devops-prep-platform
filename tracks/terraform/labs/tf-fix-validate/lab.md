# Make the configuration validate

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

A colleague's change fails in CI. Their `main.tf` builds two things for the `orders` service:

- an SQS queue per kind of job in `var.queues` (today one: `jobs`), named `tftrack-orders-jobs-<suffix>`;
- a DynamoDB table, `tftrack-orders-<suffix>`, with `PROVISIONED` billing and 1 read and 1 write capacity unit, which stays in the free tier.

CI runs three steps, and the change has to pass all of them:

```sh
terraform fmt -check -recursive   # the layout
terraform validate                # the configuration is valid, without asking AWS
terraform plan                    # Terraform can work out the changes, which does ask AWS
```

Fix `main.tf` (and `variables.tf`, if you want) so every step passes, without changing what it builds. `provider.tf` gives you `var.suffix`, this Attempt's unique end for names. Read it, but leave it as it is.

`validate` checks syntax, types and references with the provider's schema, but no real values from AWS. It stops at the first errors it finds, so fixing one can reveal the next. Run it after every fix.

**Do not apply.** This is a review: the check reads the plan, and nothing is created in AWS. The check passes when:

- `terraform fmt -check` finds nothing to reformat
- `terraform validate` says the configuration is valid
- `terraform plan` succeeds and has changes to make
- the plan creates exactly the queue and the table above, with those names, and nothing else
- the table is planned as `PROVISIONED` with 1 read and 1 write unit

Then press **Check**.

If you did apply, run `terraform destroy` before you Check. Once you have passed or given up, leaving the Lab destroys anything left in state.
