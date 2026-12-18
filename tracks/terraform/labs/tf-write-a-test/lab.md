# Write terraform test for a module

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

The platform team's `modules/bucket` makes the S3 buckets other teams use. It refuses a name that does not start with `tftrack-` (a `validation` block on `var.name`), turns versioning on, and outputs the bucket's ARN. Nobody has tested it, so a change that breaks either promise would reach every team. Write the tests in `tests/bucket.tftest.hcl`:

- a plan run with a good name, which checks that versioning is `Enabled`;
- a plan run with a bad name, such as `reports-bucket`, which expects the name to be refused;
- an apply run, which creates the real bucket and checks its ARN. Terraform destroys it at the end of the file.

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `modules/bucket/`: the module under test. Read it, but leave it as it is.
- `main.tf`: how the team calls the module. Nothing in this Lab applies it.
- `tests/bucket.tftest.hcl`: empty. This is where you work.

```sh
terraform init              # again after you add a module block to a run: init installs it
terraform test              # runs every tests/*.tftest.hcl
terraform test -verbose     # also prints each run's plan or state
```

The check runs your tests, then breaks the module twice in a copy of `/lab` and runs only your plan runs against each copy. It passes when:

- `terraform test` passes
- the tests have a plan run, a run with `expect_failures`, and a run that applies
- your plan runs fail when the module's `validation` block is deleted
- your plan runs fail when the module sets versioning to `Suspended`
- no bucket from the tests is left in AWS

The check's own runs are plan only: only your apply run creates a bucket, and destroys it again. Then press **Check**.

Leaving the Lab deletes any bucket a test run left behind, for example when you stopped `terraform test` part way.
