# Shared by every Terraform Lab: copied from tracks/terraform/lab-template, not an editor file.
# Credentials, region (AWS_REGION) and default tags (TF_AWS_DEFAULT_TAGS_*) come from the environment the app sets.

variable "account_id" {
  description = "The sandbox account, from TF_VAR_account_id. The provider refuses any other."
  type        = string
}

variable "suffix" {
  description = "This Attempt's name suffix, written into terraform.auto.tfvars by setup.sh."
  type        = string
}

provider "aws" {
  allowed_account_ids = [var.account_id]
}

data "aws_region" "current" {}

locals {
  # Bucket names end in the account regional namespace's -<account>-<region>-an: no other account can ever own them.
  bucket_tail = "${var.suffix}-${var.account_id}-${data.aws_region.current.region}-an"
}

# Kept in state, so setup.sh reuses the suffix when the sandbox is rebuilt on saved state.
output "suffix" {
  value = var.suffix
}
