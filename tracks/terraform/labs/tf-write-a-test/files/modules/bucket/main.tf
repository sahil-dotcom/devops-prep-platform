terraform {
  required_version = ">= 1.7"
  required_providers {
    # bucket_namespace needs 6.75 or later.
    aws = { source = "hashicorp/aws", version = ">= 6.75" }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_s3_bucket" "this" {
  # The account regional namespace: the name ends in -<account>-<region>-an, so no other account can ever own it.
  bucket           = "${var.name}-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.region}-an"
  bucket_namespace = "account-regional"
  force_destroy    = true
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}
