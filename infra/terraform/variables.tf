# ==============================================================================
# Algions Platform — Terraform Input Variables
# ==============================================================================

variable "aws_region" {
  description = "Target AWS region for infrastructure deployment"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Target deployment environment (staging or production)"
  type        = string
  default     = "production"
}

variable "app_name" {
  description = "Application identifier tag and naming prefix"
  type        = string
  default     = "algions-ecommerce"
}

variable "instance_type" {
  description = "EC2 compute instance type (defaults to cost-effective t3.medium)"
  type        = string
  default     = "t3.medium"
}

variable "vpc_cidr" {
  description = "CIDR block for the dedicated application VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public application subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "allowed_ingress_cidrs" {
  description = "CIDR blocks permitted to access public HTTP (80) and HTTPS (443)"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "root_volume_size" {
  description = "Root gp3 EBS volume size in gigabytes"
  type        = number
  default     = 30
}

variable "db_volume_size" {
  description = "Persistent gp3 EBS volume size in gigabytes for PostgreSQL storage"
  type        = number
  default     = 20
}

variable "backup_retention_days" {
  description = "Number of days before expiring PostgreSQL backups in S3"
  type        = number
  default     = 30
}

variable "log_retention_days" {
  description = "CloudWatch log group retention period in days (bounded to control costs)"
  type        = number
  default     = 14
}

variable "github_repository" {
  description = "GitHub repository identifier for OIDC federation (owner/repo)"
  type        = string
  default     = "Areeb8792/Alg-eCom"
}

variable "domain_name" {
  description = "Optional custom domain name for application HTTPS ingress (e.g. store.algions.com)"
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "Optional Route 53 Hosted Zone ID for automatic DNS record registration"
  type        = string
  default     = ""
}

variable "enable_alarms" {
  description = "Enable CloudWatch metric alarms for CPU, status checks, and disk"
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Optional email address to subscribe to SNS infrastructure alerts"
  type        = string
  default     = ""
}
