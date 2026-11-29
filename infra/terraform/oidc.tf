# ==============================================================================
# Algions Platform — GitHub Actions OIDC Authentication & Scoped Roles
# Eliminates long-lived AWS Access Keys using OpenID Connect (OIDC) federation.
# ==============================================================================

# Fetch GitHub Actions OIDC TLS Thumbprint
data "tls_certificate" "github" {
  url = "https://token.actions.githubusercontent.com/.well-known/openid-configuration"
}

# GitHub OIDC Identity Provider (Created or referenced if pre-existing)
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.github.certificates[0].sha1_fingerprint]

  tags = {
    Name = "GitHub-OIDC-Provider"
  }
}

# 1. GitHub Infrastructure Role (Used by CI/CD to plan & apply Terraform)
resource "aws_iam_role" "github_infra_role" {
  name = "${var.app_name}-${var.environment}-github-infra-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = [
              "repo:${var.github_repository}:ref:refs/heads/main",
              "repo:${var.github_repository}:ref:refs/heads/feature/*",
              "repo:${var.github_repository}:pull_request"
            ]
          }
        }
      }
    ]
  })

  tags = {
    Name    = "${var.app_name}-${var.environment}-github-infra-role"
    Purpose = "Terraform Infrastructure Provisioning via GitHub Actions"
  }
}

# Policy for Infrastructure Role (Scoped to VPC, EC2, S3, IAM, SecretsManager in target region)
resource "aws_iam_policy" "github_infra_policy" {
  name        = "${var.app_name}-${var.environment}-github-infra-policy"
  description = "Allows GitHub Actions runner to manage Algions Terraform resources"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "TerraformStateS3Access"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          "arn:aws:s3:::${var.app_name}-${var.environment}-tfstate-*",
          "arn:aws:s3:::${var.app_name}-${var.environment}-tfstate-*/*"
        ]
      },
      {
        Sid    = "ResourceManagement"
        Effect = "Allow"
        Action = [
          "ec2:*",
          "s3:*",
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:GetInstanceProfile",
          "iam:PassRole",
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetSecretValue",
          "secretsmanager:ListSecrets",
          "cloudwatch:*",
          "sns:*"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "github_infra_attach" {
  role       = aws_iam_role.github_infra_role.name
  policy_arn = aws_iam_policy.github_infra_policy.arn
}

# 2. GitHub Deployment Role (Used by CI/CD to run Ansible over Systems Manager)
resource "aws_iam_role" "github_deploy_role" {
  name = "${var.app_name}-${var.environment}-github-deploy-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = [
              "repo:${var.github_repository}:ref:refs/heads/main",
              "repo:${var.github_repository}:ref:refs/heads/feature/*",
              "repo:${var.github_repository}:pull_request"
            ]
          }
        }
      }
    ]
  })

  tags = {
    Name    = "${var.app_name}-${var.environment}-github-deploy-role"
    Purpose = "Application Deployment and Ansible SSM Orchestration"
  }
}

# Policy for Application Deployment Role (SSM commands, S3 transfer bucket, EC2 describe)
resource "aws_iam_policy" "github_deploy_policy" {
  name        = "${var.app_name}-${var.environment}-github-deploy-policy"
  description = "Allows GitHub Actions runner to orchestrate application deployment via SSM"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EC2Discovery"
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:DescribeTags"
        ]
        Resource = "*"
      },
      {
        Sid    = "SSMCommandExecution"
        Effect = "Allow"
        Action = [
          "ssm:SendCommand",
          "ssm:GetCommandInvocation",
          "ssm:ListCommandInvocations",
          "ssm:DescribeInstanceInformation",
          "ssm:GetConnectionStatus",
          "ssm:StartSession",
          "ssm:TerminateSession",
          "ssm:ResumeSession"
        ]
        Resource = "*"
      },
      {
        Sid    = "AnsibleS3TransferBuffer"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          aws_s3_bucket.ansible_transfers.arn,
          "${aws_s3_bucket.ansible_transfers.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "github_deploy_attach" {
  role       = aws_iam_role.github_deploy_role.name
  policy_arn = aws_iam_policy.github_deploy_policy.arn
}
