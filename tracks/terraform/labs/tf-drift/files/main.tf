resource "aws_s3_bucket" "logs" {
  bucket           = "tftrack-logs-${local.bucket_tail}"
  bucket_namespace = "account-regional"
  force_destroy    = true

  tags = {
    retention = "30d"
  }
}

resource "aws_sqs_queue" "jobs" {
  name                      = "tftrack-jobs-${var.suffix}"
  message_retention_seconds = 345600 # 4 days
}
