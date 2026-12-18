resource "aws_s3_bucket" "logs" {
  bucket           = "tftrack-logs-${local.bucket_tail}"
  bucket_namespace = "account-regional"
  force_destroy    = true

  # Unchanged: apply puts retention back and removes the hand-added debug tag.
  tags = {
    retention = "30d"
  }
}

resource "aws_sqs_queue" "jobs" {
  name = "tftrack-jobs-${var.suffix}"
  # The incident's change, kept on purpose: the code now says what AWS says.
  message_retention_seconds = 1209600 # 14 days
}
