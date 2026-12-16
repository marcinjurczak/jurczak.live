variable "project_name" {
  description = "Short project prefix used for resource naming."
  type        = string
  default     = "portfolio"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,28}[a-z0-9]$", var.project_name))
    error_message = "project_name must be 2-30 lowercase alphanumeric characters or hyphens, starting and ending with an alphanumeric character."
  }
}

variable "aws_region" {
  description = "AWS region for the Terraform remote state S3 bucket."
  type        = string
  default     = "eu-north-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z-]+-[0-9]$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier (e.g. eu-central-1, eu-north-1)."
  }
}
