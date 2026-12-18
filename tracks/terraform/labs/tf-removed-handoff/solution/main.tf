resource "aws_sqs_queue" "events" {
  name = "tftrack-events-${var.suffix}"
}

# Handed to the platform team: Terraform forgets the bucket and leaves it, and its objects, in AWS.
removed {
  from = aws_s3_bucket.shared

  lifecycle {
    destroy = false
  }
}
