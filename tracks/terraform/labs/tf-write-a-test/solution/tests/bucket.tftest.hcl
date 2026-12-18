# Every run tests the module itself, not the root configuration.
variable "suffix" {
  type = string
}

variables {
  name = "tftrack-test-${var.suffix}"
}

run "good_name_plans_versioned" {
  command = plan
  module {
    source = "./modules/bucket"
  }

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Enabled"
    error_message = "Versioning must be Enabled."
  }
}

run "bad_name_rejected" {
  command = plan
  module {
    source = "./modules/bucket"
  }
  variables {
    name = "reports-bucket"
  }

  expect_failures = [var.name]
}

run "creates_bucket" {
  module {
    source = "./modules/bucket"
  }

  assert {
    condition     = startswith(output.arn, "arn:aws:s3:::tftrack-test-")
    error_message = "The ARN must name the bucket."
  }
}
