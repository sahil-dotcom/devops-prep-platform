variable "release" {
  description = "The release the jobs queue belongs to. Each release gets a queue with a new name."
  type        = string
  default     = "r1"
}

# Every order the shop has taken. Terraform must never destroy it.
resource "aws_dynamodb_table" "orders" {
  name           = "tftrack-orders-${var.suffix}"
  billing_mode   = "PROVISIONED"
  read_capacity  = 1
  write_capacity = 1
  hash_key       = "id"

  attribute {
    name = "id"
    type = "S"
  }

  lifecycle {
    # Any plan that would destroy the table fails, destroy plans included.
    prevent_destroy = true
  }
}

# Workers poll this queue all the time: it must never be missing, not even during a release.
resource "aws_sqs_queue" "jobs" {
  name = "tftrack-jobs-${var.suffix}-${var.release}"

  lifecycle {
    # A new name replaces the queue: make the new one first, then delete the old one.
    create_before_destroy = true
  }
}
