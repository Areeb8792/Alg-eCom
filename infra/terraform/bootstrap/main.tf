# ==============================================================================
# Algions Platform — Terraform Remote State Bootstrap Configuration
# Provisions an encrypted, versioned, locked S3 bucket for Terraform remote state.
# Native S3 state locking (use_lockfile = true) supported in Terraform 1.10+.
# No deprecated DynamoDB table required.
# ==============================================================================

terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "Algions-AI-Labs"
      Application = var.app_name
      Environment = var.environment
      ManagedBy   = "Terraform-Bootstrap"
    }
  }
}

data "aws_caller_identity" "current" {}

# S3 Bucket for Terraform Remote State
resource "aws_s3_bucket" "terraform_state" {
  bucket        = "${var.app_name}-${var.environment}-tfstate-${data.aws_caller_identity.current.account_id}"
  force_destroy = false

  tags = {
    Name        = "${var.app_name}-${var.environment}-tfstate"
    Description = "Encrypted S3 bucket for Terraform remote state storage"
  }
}

# Server-Side Encryption (SSE-S3 with AES256)
resource "aws_s3_bucket_server_side_encryption_configuration" "state_encryption" {
  bucket = aws_s3_bucket.terraform_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Versioning for State History and Rollback Resilience
resource "aws_s3_bucket_versioning" "state_versioning" {
  bucket = aws_s3_bucket.terraform_state.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Block All Public Access to State Bucket
resource "aws_s3_bucket_public_access_block" "state_public_block" {
  bucket = aws_s3_bucket.terraform_state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce TLS/HTTPS for State Transfers
resource "aws_s3_bucket_policy" "state_enforce_tls" {
  bucket = aws_s3_bucket.terraform_state.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLSRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.terraform_state.arn,
          "${aws_s3_bucket.terraform_state.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
