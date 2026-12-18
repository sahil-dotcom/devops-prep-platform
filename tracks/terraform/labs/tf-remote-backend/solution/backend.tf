terraform {
  # Partial configuration: the bucket and key are this Attempt's, given to init with -backend-config (a backend block cannot read variables).
  # The region comes from AWS_REGION.
  backend "s3" {
    # S3's own lock object, terraform.tfstate.tflock, next to the state. No DynamoDB table.
    use_lockfile = true
  }
}
