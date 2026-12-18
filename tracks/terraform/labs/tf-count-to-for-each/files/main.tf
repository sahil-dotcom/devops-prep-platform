locals {
  queues = ["orders", "payments", "refunds"]
}

resource "aws_sqs_queue" "q" {
  count = length(local.queues)
  name  = "tftrack-${local.queues[count.index]}-${var.suffix}"
}
