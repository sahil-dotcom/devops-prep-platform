# Adopt a bucket made with the AWS CLI

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

A colleague made a reports bucket by hand, with the AWS CLI, before the team used Terraform. It is in production now: it is versioned, tagged `team = finance` and `env = prod`, and holds `marker.txt`. Bring it under Terraform without changing or recreating it.

The bucket is `tftrack-legacy-${local.bucket_tail}`, in the account regional namespace. Setup printed its full name, and you can see it with:

```sh
echo "tftrack-legacy-$(terraform output -raw suffix)-$TF_VAR_account_id-$AWS_REGION-an"
aws s3api get-bucket-tagging --bucket <that name>
```

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account, and `local.bucket_tail`. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `import.tf` and `main.tf`: empty. This is where you work.

Write an `import` block for the bucket in `import.tf`, and the `aws_s3_bucket` resource it goes into in `main.tf`. Plan, read the plan, apply. The plan must import the bucket: it must not create or destroy one.

Add `force_destroy = true` to the bucket. When the Attempt ends, the app deletes it, and a versioned bucket with objects cannot be deleted without it.

The check reads your configuration, your state and AWS. It passes when:

- an `import` block is in your `.tf` files
- state holds an `aws_s3_bucket` for the hand-made bucket
- the bucket still holds `marker.txt`, so it was never recreated
- its tags in AWS still include `team = finance` and `env = prod`
- `terraform plan` has nothing to change

The check never applies for you. Then press **Check**.

State stays in `/lab/terraform.tfstate`. When you leave the Lab unfinished, the app keeps it with your files, and the bucket waits for you. Once you have passed or given up, leaving the Lab deletes the bucket.
