resource "random_password" "db" {
  length  = 20
  special = false
}

# The database password, which the app reads at start. A SecureString: encrypted with the AWS managed key aws/ssm.
resource "aws_ssm_parameter" "db_password" {
  name = "/tftrack/${var.suffix}/db_password"
  type = "SecureString"
  # A practice value for a database that does not exist: fake- says so.
  value = "fake-${random_password.db.result}"
}
