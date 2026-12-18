output "db_password" {
  value     = aws_ssm_parameter.db_password.value
  sensitive = true
}
