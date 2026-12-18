locals {
  # payments is retired. A set has no order, so removing a name never shifts the others.
  queues = toset(["orders", "refunds"])
}

resource "aws_sqs_queue" "q" {
  for_each = local.queues
  name     = "tftrack-${each.key}-${var.suffix}"
}

# The queues that stay keep their real queue: only their address in state changes.
moved {
  from = aws_sqs_queue.q[0]
  to   = aws_sqs_queue.q["orders"]
}

moved {
  from = aws_sqs_queue.q[2]
  to   = aws_sqs_queue.q["refunds"]
}
