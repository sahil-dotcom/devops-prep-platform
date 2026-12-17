output "env" {
  description = "Paste into the repo's .env, after AWS_PROFILE."
  value       = <<-EOT
    TFTRACK_ACCOUNT_ID=${local.account}
    TFTRACK_REGION=${var.region}
    TFTRACK_ROLE_ARN=${aws_iam_role.lab.arn}
  EOT
}
