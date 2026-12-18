# Ephemeral: generated on every plan and apply, and never written to state or a plan file.
ephemeral "random_password" "db" {
  length  = 20
  special = false
}

# The database password, which the app reads at start. A SecureString: encrypted with the AWS managed key aws/ssm.
resource "aws_ssm_parameter" "db_password" {
  name = "/tftrack/${var.suffix}/db_password"
  type = "SecureString"
  # Write-only: sent to SSM, never stored in state. A practice value for a database that does not exist: fake- says so.
  value_wo = "fake-${ephemeral.random_password.db.result}"
  # Terraform sends value_wo only when this changes: raise it to rotate the password.
  value_wo_version = 1
}
