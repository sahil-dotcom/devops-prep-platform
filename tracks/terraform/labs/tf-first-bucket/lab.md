# Create a versioned, tagged bucket

Runs on your real AWS sandbox. Credentials and `terraform init` are ready. Leave `provider.tf` and `versions.tf` as they are.

In `main.tf`, create an S3 bucket:

- named `tftrack-assets-${local.bucket_tail}`, with `bucket_namespace = "account-regional"`
- with versioning enabled
- tagged `owner = "learner"` (the `Track` and `AttemptId` tags are added for you)
- with `force_destroy = true`, so the app can delete it when you finish

Run `terraform apply`, then press **Check**. It passes when the bucket has versioning `Enabled`, has its tags, and `terraform plan` shows no changes.
