resource "aws_sqs_queue" "jobs" {
  name = "tftrack-jobs-${var.suffix}"
}

resource "aws_ssm_parameter" "endpoint" {
  name  = "tftrack-endpoint-${var.suffix}"
  type  = "String"
  value = aws_sqs_queue.jobs.url
}
