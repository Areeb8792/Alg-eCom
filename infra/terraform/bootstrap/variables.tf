variable "aws_region" {
  description = "Target AWS region for Terraform state storage"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Target environment name (staging or production)"
  type        = string
  default     = "production"
}

variable "app_name" {
  description = "Application identifier prefix"
  type        = string
  default     = "algions-ecommerce"
}
