# Stop managing a bucket without deleting it

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

Your stack made two things: the queue `tftrack-events-<suffix>`, which stays yours, and the bucket `tftrack-shared-${local.bucket_tail}`, which the platform team now owns. Their data is already in it (`keep.txt`). Take the bucket out of your configuration and your state without deleting it or anything in it, and without touching the queue.

```sh
terraform state list                                       # the queue and the bucket
aws s3 ls "s3://tftrack-shared-$(terraform output -raw suffix)-$TF_VAR_account_id-$AWS_REGION-an"
```

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account, and `local.bucket_tail`. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `main.tf`: the queue and the bucket. This is where you work.

Plan before you apply, and read what the plan would do to the bucket.

The check reads your state and AWS. It passes when:

- the bucket still exists and still holds `keep.txt`
- state no longer holds the bucket
- the queue is still in state, and is the original one
- `terraform plan` has nothing to change

The check never applies for you. Then press **Check**.

State stays in `/lab/terraform.tfstate`. When you leave the Lab unfinished, the app keeps it with your files. Once you have passed or given up, leaving the Lab destroys the queue, and also deletes the bucket you handed off: it still carries this Attempt's tags, so the app finds it by tag.
