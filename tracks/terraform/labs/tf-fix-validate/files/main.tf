# A queue per kind of job, and the table that records them. CI says this fails: fix it without changing what it builds.
resource "aws_sqs_queue" "jobs" {
  for_each = var.queues
      name = "tftrack-${var.name}-${each.key}-${var.suffix}"
  message_retention_seconds = 86400
}

resource "aws_dynamodb_table" "jobs" {
  name         = "tftrack-${var.nme}-${var.suffix}"
  billing_mode = "PROVISIONED"
  read_capacity  = "one"
  write_capacity = 1
  hash_key       = "id"

  attribute {
    name = "id"
    type = "S"
  }
}
