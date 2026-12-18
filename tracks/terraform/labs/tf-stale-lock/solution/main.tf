# The change the CI runner was applying when it was killed: a dead-letter queue for billing.
resource "aws_sqs_queue" "billing_dlq" {
  name = "tftrack-billing-dlq-${var.suffix}"
}

# The runner created the queue but died before it wrote state: adopt it instead of creating it again. The id of a queue is its URL.
import {
  to = aws_sqs_queue.billing_dlq
  id = "https://sqs.${data.aws_region.current.region}.amazonaws.com/${var.account_id}/tftrack-billing-dlq-${var.suffix}"
}

resource "aws_sqs_queue" "billing" {
  name = "tftrack-billing-${var.suffix}"

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.billing_dlq.arn
    maxReceiveCount     = 5
  })
}
