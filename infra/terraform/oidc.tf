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
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  thumbprint_list = [
    "d367a47959a77b088bec4fe3e7dd3ec9ba733ab5",
    "cbcfd09ce3cd22d99d94e58f92e9898fbee51a5e",
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58760252c5f275e3537138e617577a12e8a4a2",
    "ab9d0263244dd0326eb67015705a667e79cfe998"
  ]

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
              "repo:${var.github_repository}:*",
              "repo:${var.github_repository}*:*",
              "repo:${lower(var.github_repository)}*:*",
              "repo:Areeb8792*/Alg-eCom*:*",
              "repo:Areeb8792@150373171/Alg-eCom@1452627726:*"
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
        Sid    = "S3GlobalRead"
        Effect = "Allow"
        Action = [
          "s3:ListAllMyBuckets",
          "s3:GetAccountPublicAccessBlock"
        ]
        Resource = "*"
      },
      {
        Sid    = "S3StateAndBucketManagement"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
          "s3:GetBucketVersioning",
          "s3:GetBucketAcl",
          "s3:GetBucketPolicy",
          "s3:GetBucketPublicAccessBlock",
          "s3:GetLifecycleConfiguration",
          "s3:GetEncryptionConfiguration",
          "s3:CreateBucket",
          "s3:PutBucketPolicy",
          "s3:PutBucketVersioning",
          "s3:PutBucketPublicAccessBlock",
          "s3:PutLifecycleConfiguration",
          "s3:PutEncryptionConfiguration",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          "arn:aws:s3:::algions-ecommerce-terraform-state-${data.aws_caller_identity.current.account_id}",
          "arn:aws:s3:::algions-ecommerce-terraform-state-${data.aws_caller_identity.current.account_id}/*",
          aws_s3_bucket.backups.arn,
          "${aws_s3_bucket.backups.arn}/*",
          aws_s3_bucket.ansible_transfers.arn,
          "${aws_s3_bucket.ansible_transfers.arn}/*"
        ]
      },
      {
        Sid    = "IAMPassRole"
        Effect = "Allow"
        Action = [
          "iam:PassRole"
        ]
        Resource = aws_iam_role.ec2_role.arn
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "ec2.amazonaws.com"
          }
        }
      },
      {
        Sid    = "IAMRoleAndPolicyManagement"
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "iam:GetInstanceProfile",
          "iam:GetPolicy",
          "iam:GetPolicyVersion",
          "iam:ListPolicyVersions",
          "iam:CreatePolicy",
          "iam:CreatePolicyVersion",
          "iam:DeletePolicyVersion",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:AddRoleToInstanceProfile",
          "iam:RemoveRoleFromInstanceProfile"
        ]
        Resource = [
          aws_iam_role.ec2_role.arn,
          aws_iam_role.github_infra_role.arn,
          aws_iam_role.github_deploy_role.arn,
          aws_iam_policy.backup_s3_policy.arn,
          aws_iam_policy.ansible_ssm_s3_policy.arn,
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${var.app_name}-${var.environment}-*",
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:instance-profile/${var.app_name}-${var.environment}-*"
        ]
      },
      {
        Sid    = "SecretsManagerMetadata"
        Effect = "Allow"
        Action = [
          "secretsmanager:DescribeSecret",
          "secretsmanager:ListSecrets",
          "secretsmanager:CreateSecret",
          "secretsmanager:TagResource",
          "secretsmanager:UntagResource"
        ]
        Resource = "*"
      },
      {
        Sid    = "InfrastructureResourceManagement"
        Effect = "Allow"
        Action = [
          "ec2:*",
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
              "repo:${var.github_repository}:*",
              "repo:${var.github_repository}*:*",
              "repo:${lower(var.github_repository)}*:*",
              "repo:Areeb8792*/Alg-eCom*:*",
              "repo:Areeb8792@150373171/Alg-eCom@1452627726:*"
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
          "ec2:DescribeTags",
          "ec2:DescribeAvailabilityZones",
          "ec2:DescribeRegions"
        ]
        Resource = "*"
      },
      {
        Sid    = "SSMDiscovery"
        Effect = "Allow"
        Action = [
          "ssm:DescribeInstanceInformation",
          "ssm:GetConnectionStatus",
          "ssm:GetCommandInvocation",
          "ssm:ListCommandInvocations"
        ]
        Resource = "*"
      },
      {
        Sid    = "SSMCommandExecution"
        Effect = "Allow"
        Action = [
          "ssm:SendCommand"
        ]
        Resource = [
          aws_instance.app_server.arn,
          "arn:aws:ssm:${data.aws_region.current.name}:*:document/AWS-RunShellScript",
          "arn:aws:ssm:${data.aws_region.current.name}:*:document/AWS-RunPowerShellScript"
        ]
      },
      {
        Sid    = "SSMSessionExecution"
        Effect = "Allow"
        Action = [
          "ssm:StartSession",
          "ssm:TerminateSession",
          "ssm:ResumeSession"
        ]
        Resource = [
          aws_instance.app_server.arn,
          "arn:aws:ssm:${data.aws_region.current.name}:*:document/AWS-StartSSHSession",
          "arn:aws:ssm:${data.aws_region.current.name}:*:document/SSM-SessionManagerRunShell"
        ]
      },
      {
        Sid    = "AnsibleS3TransferBuffer"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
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
