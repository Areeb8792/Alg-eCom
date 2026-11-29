# ==============================================================================
# Algions Platform — Least-Privilege IAM Roles & Instance Profile
# Scoped for Systems Manager, Secrets Manager, S3 Backups, and CloudWatch.
# ==============================================================================

# EC2 Instance IAM Role
resource "aws_iam_role" "ec2_role" {
  name = "${var.app_name}-${var.environment}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.app_name}-${var.environment}-ec2-role"
  }
}

# Attach AWS Systems Manager Managed Policy (Enables SSM Session Manager & Commands)
resource "aws_iam_role_policy_attachment" "ssm_policy_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Attach CloudWatch Agent Policy (Enables system metric collection and log publishing)
resource "aws_iam_role_policy_attachment" "cloudwatch_agent_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

# Least-Privilege Policy: S3 Database Backup Upload & Verification
resource "aws_iam_policy" "backup_s3_policy" {
  name        = "${var.app_name}-${var.environment}-backup-s3-policy"
  description = "Allows instance to upload and verify database backups in S3"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ListBackupBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = aws_s3_bucket.backups.arn
      },
      {
        Sid    = "BackupObjectOperations"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject"
        ]
        Resource = "${aws_s3_bucket.backups.arn}/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "backup_policy_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.backup_s3_policy.arn
}

# Least-Privilege Policy: S3 Temporary Ansible SSM File Transfers
resource "aws_iam_policy" "ansible_ssm_s3_policy" {
  name        = "${var.app_name}-${var.environment}-ansible-ssm-s3-policy"
  description = "Allows Ansible SSM connection plugin to stage transient files in S3"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AnsibleBucketList"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = aws_s3_bucket.ansible_transfers.arn
      },
      {
        Sid    = "AnsibleObjectOperations"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "${aws_s3_bucket.ansible_transfers.arn}/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ansible_ssm_s3_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.ansible_ssm_s3_policy.arn
}

# Least-Privilege Policy: Read-Only Access to Application Secrets Manager Container
resource "aws_iam_policy" "secrets_read_policy" {
  name        = "${var.app_name}-${var.environment}-secrets-read-policy"
  description = "Grants instance read-only access to runtime application secrets"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadApplicationSecret"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = aws_secretsmanager_secret.app_secrets.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "secrets_read_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.secrets_read_policy.arn
}

# Instance Profile Attached to the EC2 Host
resource "aws_iam_instance_profile" "ec2_instance_profile" {
  name = "${var.app_name}-${var.environment}-profile"
  role = aws_iam_role.ec2_role.name
}
