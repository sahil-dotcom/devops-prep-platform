variable "name" {
  description = "The start of the bucket's name. The module adds -<account>-<region>-an."
  type        = string

  validation {
    condition     = startswith(var.name, "tftrack-")
    error_message = "The bucket name must start with tftrack-."
  }
}
