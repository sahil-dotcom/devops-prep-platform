output "env" {
  description = "Paste into the repo's .env, after AWS_PROFILE."
  value       = <<-EOT
    TFTRACK_ACCOUNT_ID=${local.account}
    TFTRACK_REGION=${var.region}
    TFTRACK_ROLE_ARN=${aws_iam_role.lab.arn}
    TFTRACK_STATE_BUCKET=${aws_s3_bucket.state.bucket}
  EOT
}
