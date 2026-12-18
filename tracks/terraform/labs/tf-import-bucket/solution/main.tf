resource "aws_s3_bucket" "reports" {
  bucket           = "tftrack-legacy-${local.bucket_tail}"
  bucket_namespace = "account-regional"
  # Lets destroy empty the bucket, every version included. Lives only in state, so it changes nothing in AWS.
  force_destroy = true

  tags = {
    team = "finance"
    env  = "prod"
  }
}
