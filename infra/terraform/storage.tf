# ==============================================================================
# Algions Platform — Persistent Storage Architecture
# 1. Encrypted S3 bucket for off-site PostgreSQL database backups (Neon dumps)
# 2. Dedicated ephemeral S3 bucket for Ansible SSM file transfers
# (Dedicated EBS database volume removed; production database is hosted on Neon)
# ==============================================================================

# S3 Encrypted Backup Storage with Automated Lifecycle Expiration
resource "aws_s3_bucket" "backups" {
  bucket        = "${var.app_name}-${var.environment}-backups-${data.aws_caller_identity.current.account_id}"
  force_destroy = false

  tags = {
    Name        = "${var.app_name}-${var.environment}-backups"
    Purpose     = "Database Disasters Recovery Backups"
    Environment = var.environment
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "backups_encryption" {
  bucket = aws_s3_bucket.backups.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "backups_versioning" {
  bucket = aws_s3_bucket.backups.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "backups_public_block" {
  bucket = aws_s3_bucket.backups.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "backups_lifecycle" {
  bucket = aws_s3_bucket.backups.id

  rule {
    id     = "expire-database-backups"
    status = "Enabled"

    filter {}

    expiration {
      days = var.backup_retention_days
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

resource "aws_s3_bucket_policy" "backups_enforce_tls" {
  bucket = aws_s3_bucket.backups.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLSRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.backups.arn,
          "${aws_s3_bucket.backups.arn}/*"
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

# Dedicated Temporary S3 Bucket for Ansible Systems Manager (SSM) File Transfers
# Versioning disabled; short 1-day expiration policy cleans up transient artifacts.
resource "aws_s3_bucket" "ansible_transfers" {
  bucket        = "${var.app_name}-${var.environment}-ansible-ssm-${data.aws_caller_identity.current.account_id}"
  force_destroy = true

  tags = {
    Name        = "${var.app_name}-${var.environment}-ansible-ssm"
    Purpose     = "Ansible SSM Temporary File Transfer Buffer"
    Environment = var.environment
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "ansible_transfers_encryption" {
  bucket = aws_s3_bucket.ansible_transfers.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "ansible_transfers_public_block" {
  bucket = aws_s3_bucket.ansible_transfers.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "ansible_transfers_lifecycle" {
  bucket = aws_s3_bucket.ansible_transfers.id

  rule {
    id     = "expire-transient-ansible-files-daily"
    status = "Enabled"

    filter {}

    expiration {
      days = 1
    }
  }
}

resource "aws_s3_bucket_policy" "ansible_transfers_enforce_tls" {
  bucket = aws_s3_bucket.ansible_transfers.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLSRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.ansible_transfers.arn,
          "${aws_s3_bucket.ansible_transfers.arn}/*"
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
