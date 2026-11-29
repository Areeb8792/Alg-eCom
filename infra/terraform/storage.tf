# ==============================================================================
# Algions Platform — Persistent Storage Architecture
# 1. Independent EBS volume for PostgreSQL (Preserved across EC2 replacements)
# 2. Encrypted S3 bucket for off-site PostgreSQL database backups
# 3. Dedicated ephemeral S3 bucket for Ansible SSM file transfers
# ==============================================================================

# Persistent EBS Volume for Database (Co-located in the same Availability Zone)
resource "aws_ebs_volume" "postgres_data" {
  availability_zone = aws_instance.app_server.availability_zone
  size              = var.db_volume_size
  type              = "gp3"
  encrypted         = true

  tags = {
    Name        = "${var.app_name}-${var.environment}-postgres-data"
    Component   = "database-storage"
    Environment = var.environment
  }

  lifecycle {
    prevent_destroy = false
  }
}

# Attachment to EC2 Instance (Presented as /dev/sdf)
resource "aws_volume_attachment" "postgres_data_attach" {
  device_name                    = "/dev/sdf"
  volume_id                      = aws_ebs_volume.postgres_data.id
  instance_id                    = aws_instance.app_server.id
  stop_instance_before_detaching = true
}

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
