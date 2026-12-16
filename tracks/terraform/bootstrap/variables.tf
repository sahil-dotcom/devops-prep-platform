variable "region" {
  description = "The one region the Lab role may use."
  type        = string
  default     = "us-east-1"
}

variable "sso_permission_set" {
  description = "Name of the IAM Identity Center permission set you sign in with (for example AdministratorAccess). Only roles from it may assume the Lab role."
  type        = string
}

variable "budget_email" {
  description = "Email address for budget alerts and the budget action."
  type        = string
}

variable "budget_limit_usd" {
  description = "Monthly budget. At 100% of actual spend the Lab role is denied everything."
  type        = number
  default     = 5
}
