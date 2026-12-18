# The change the CI runner was applying when it was killed: a dead-letter queue for billing.
resource "aws_sqs_queue" "billing_dlq" {
  name = "tftrack-billing-dlq-${var.suffix}"
}

resource "aws_sqs_queue" "billing" {
  name = "tftrack-billing-${var.suffix}"

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.billing_dlq.arn
    maxReceiveCount     = 5
  })
}
