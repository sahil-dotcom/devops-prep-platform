# Move local state to S3 with native locking

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

The project keeps its state in `/lab/terraform.tfstate`, on one machine, with no lock: setup has applied it there, an SQS queue and an SSM parameter that holds the queue's URL. Move that state to the state bucket you created on the Terraform Track page, without recreating anything:

- bucket: the state bucket, `echo $TF_VAR_state_bucket`;
- key: `attempts/<AttemptId>/terraform.tfstate`, with `echo $TF_VAR_attempt` for the AttemptId;
- locking: S3's own lock file, `use_lockfile = true`, and no DynamoDB table.

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `main.tf`: the queue and the parameter. Leave it as it is.
- `backend.tf`: empty. This is where you work.

```sh
terraform state list            # the two resources, from the local file
# write the backend in backend.tf, then:
terraform init -migrate-state
terraform state list            # the same two, now from S3
terraform plan                  # should say: No changes
```

After the migration Terraform leaves `terraform.tfstate` empty and keeps the old state in `terraform.tfstate.backup`. Once `terraform state list` reads both resources from S3, delete both files from `/lab`.

The check reads your configuration, the state bucket and AWS. It passes when:

- state is in the state bucket at `attempts/<AttemptId>/terraform.tfstate`
- the remote state holds exactly the queue and the parameter, so it was migrated, not started afresh
- `backend.tf` uses the `s3` backend with `use_lockfile = true`, and no `dynamodb_table`
- no `terraform.tfstate` in `/lab` still holds the resources
- `terraform plan` has nothing to change, run with locking on

The check never applies for you. Then press **Check**.

Until you migrate, state stays in `/lab/terraform.tfstate`, and the app keeps it with your files when you leave the Lab unfinished. Once you have passed or given up, leaving the Lab destroys the queue and the parameter from whichever state holds them, and deletes this Attempt's objects from the state bucket. The state bucket itself stays until you delete it on the Terraform Track page.
