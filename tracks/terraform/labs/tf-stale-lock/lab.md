# Clear a dead runner's lock and finish its work

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

The team's state is in the state bucket, at `attempts/<AttemptId>/terraform.tfstate`, locked with S3's own lock file. Last week CI applied the billing queue `tftrack-billing-<suffix>`. Today's run was adding a dead-letter queue for it (`main.tf` as it is now): it created `tftrack-billing-dlq-<suffix>`, and then the CI runner was terminated before it wrote state or released the lock. The runner is gone for good. Every `terraform plan` now fails.

Get the project back to a clean plan, with the state it has, and without destroying or recreating anything that exists.

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `backend.tf`: the `s3` backend with `use_lockfile = true`. Setup gave `terraform init` the bucket and key. Leave it as it is.
- `main.tf`: the two queues. This is where you work.

```sh
terraform plan                                  # read the whole error
aws s3 ls "s3://$TF_VAR_state_bucket/attempts/$TF_VAR_attempt/"
```

The check reads your state, the state bucket and AWS. It passes when:

- the lock file is gone
- state holds both queues
- the DLQ is the one the runner created, not a new one
- the remote state is the original one (same lineage), not replaced
- `terraform plan` has nothing to change, run with locking on

The check never applies for you. Then press **Check**.

State stays in the state bucket. When you leave the Lab unfinished, the queues wait for you. Once you have passed or given up, leaving the Lab destroys both queues, deletes the DLQ by its tags if it never made it into state, and deletes every version of this Attempt's objects in the state bucket. The state bucket itself stays until you delete it on the Terraform Track page.
