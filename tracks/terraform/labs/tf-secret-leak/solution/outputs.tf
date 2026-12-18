# Where the app finds the password, not the password.
output "db_password_parameter" {
  value = aws_ssm_parameter.db_password.name
}
