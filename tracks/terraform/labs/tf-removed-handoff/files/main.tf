resource "aws_sqs_queue" "events" {
  name = "tftrack-events-${var.suffix}"
}

# The platform team owns this bucket now.
resource "aws_s3_bucket" "shared" {
  bucket           = "tftrack-shared-${local.bucket_tail}"
  bucket_namespace = "account-regional"
}
