# A queue per kind of job, and the table that records them. CI says this fails: fix it without changing what it builds.
resource "aws_sqs_queue" "jobs" {
  # for_each takes a map or a set of strings, not a list: toset() keys each queue by its name.
  for_each                  = toset(var.queues)
  name                      = "tftrack-${var.name}-${each.key}-${var.suffix}"
  message_retention_seconds = 86400
}

resource "aws_dynamodb_table" "jobs" {
  name           = "tftrack-${var.name}-${var.suffix}"
  billing_mode   = "PROVISIONED"
  read_capacity  = 1
  write_capacity = 1
  hash_key       = "id"

  attribute {
    name = "id"
    type = "S"
  }
}
