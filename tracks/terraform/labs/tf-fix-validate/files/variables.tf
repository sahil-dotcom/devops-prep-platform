variable "name" {
  description = "The service these resources belong to."
  type        = string
  default     = "orders"
}

variable "queues" {
  description = "One queue per kind of job."
  type        = list(string)
  default     = ["jobs"]
}
