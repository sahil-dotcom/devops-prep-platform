resource "aws_s3_bucket" "assets" {
  bucket           = "tftrack-assets-${local.bucket_tail}"
  bucket_namespace = "account-regional"
  # Lets destroy empty the bucket first, every version included: teardown destroys it when the Attempt ends.
  force_destroy = true

  tags = {
    owner = "learner"
  }
}

resource "aws_s3_bucket_versioning" "assets" {
  bucket = aws_s3_bucket.assets.id

  versioning_configuration {
    status = "Enabled"
  }
}
