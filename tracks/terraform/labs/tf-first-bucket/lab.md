# Create a versioned, tagged bucket

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account, and `local.bucket_tail`, this Attempt's unique end for bucket names. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned Terraform and AWS provider versions.
- `main.tf`: empty. This is where you work.

In `main.tf`, create:

- an S3 bucket named `tftrack-assets-${local.bucket_tail}`, in the account regional namespace (`bucket_namespace = "account-regional"`), so no other AWS account can ever take its name. The Lab role may only touch buckets whose names start with `tftrack-`;
- with versioning enabled;
- tagged `owner = "learner"`.

You do not write the `Track` and `AttemptId` tags: the provider adds them to everything from the `TF_AWS_DEFAULT_TAGS_*` variables in the environment. That is how the app finds and deletes whatever this Attempt leaves behind.

Add `force_destroy = true` to the bucket. When the Attempt ends, the app runs `terraform destroy`, and a bucket that still holds objects (or old versions of them) cannot be deleted without it.

Then apply it:

```sh
terraform plan
terraform apply
aws s3api get-bucket-versioning --bucket <your bucket's name>
terraform plan   # should now say: No changes
```

The check reads your state and AWS. It passes when:

- state holds an `aws_s3_bucket` and an `aws_s3_bucket_versioning` for it
- the bucket exists in AWS, with versioning `Enabled`
- its tags include `owner = learner`, and the `Track` and `AttemptId` tags of this Attempt
- `terraform plan` has nothing to change

The check never applies for you. Then press **Check**.

State stays in `/lab/terraform.tfstate`. When you leave the Lab unfinished, the app keeps it with your files, and the bucket waits for you. Once you have passed or given up, leaving the Lab destroys the bucket.
