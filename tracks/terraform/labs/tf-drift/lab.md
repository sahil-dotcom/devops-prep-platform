# Detect and reconcile drift

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

Setup applied `main.tf`: a logs bucket `tftrack-logs-${local.bucket_tail}` tagged `retention = 30d`, and a queue `tftrack-jobs-${var.suffix}` that keeps messages for 4 days. Then, during an incident, someone changed both by hand in AWS:

- the bucket's tags: `retention` is gone, and `debug = true` was added;
- the queue's message retention: raised from 4 days to 14 days.

The team met after the incident and decided:

- **keep** the 14-day retention: the code must say so too;
- **revert** the bucket's tags to what the code says.

Find the drift without changing anything, then reconcile it:

```sh
terraform plan -refresh-only   # what changed in AWS, compared with state
terraform plan                 # what an apply would do about it
```

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account, and `local.bucket_tail`. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `main.tf`: the bucket and the queue. This is where you work.

The check reads your configuration, your state and AWS. It passes when:

- the queue's message retention is 1209600 seconds (14 days) in AWS and in state
- the bucket is tagged `retention = 30d` again, and has no `debug` tag
- no `ignore_changes` hides the drift
- `terraform plan` has nothing to change

The check never applies for you. Then press **Check**.

State stays in `/lab/terraform.tfstate`. When you leave the Lab unfinished, the app keeps it with your files, and the bucket and queue wait for you. Once you have passed or given up, leaving the Lab destroys them.
