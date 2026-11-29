# ==============================================================================
# Algions Platform — Machine-Readable Infrastructure Outputs
# Interconnects Terraform outputs directly with Ansible, CI/CD, and Operations.
# ==============================================================================

output "aws_region" {
  description = "Target AWS Region where infrastructure is provisioned"
  value       = var.aws_region
}

output "vpc_id" {
  description = "Dedicated VPC Identifier"
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "Public Subnet Identifier"
  value       = aws_subnet.public.id
}

output "instance_id" {
  description = "EC2 Instance ID for AWS Systems Manager Session Connection"
  value       = aws_instance.app_server.id
}

output "elastic_ip" {
  description = "Persistent Public Elastic IP address assigned to the host"
  value       = aws_eip.app_eip.public_ip
}

output "application_url" {
  description = "Primary public URL for accessing the application"
  value       = var.domain_name != "" ? "https://${var.domain_name}" : "http://${aws_eip.app_eip.public_ip}"
}

output "postgres_volume_id" {
  description = "Persistent EBS Volume ID allocated for PostgreSQL storage"
  value       = aws_ebs_volume.postgres_data.id
}

output "backup_s3_bucket" {
  description = "Encrypted S3 bucket for automated off-site database backups"
  value       = aws_s3_bucket.backups.bucket
}

output "ansible_transfer_s3_bucket" {
  description = "Dedicated S3 bucket for temporary Ansible SSM file transfers"
  value       = aws_s3_bucket.ansible_transfers.bucket
}

output "secrets_manager_secret_arn" {
  description = "ARN of the AWS Secrets Manager container for application credentials"
  value       = aws_secretsmanager_secret.app_secrets.arn
}

output "secrets_manager_secret_name" {
  description = "Name of the AWS Secrets Manager container"
  value       = aws_secretsmanager_secret.app_secrets.name
}

output "github_infra_role_arn" {
  description = "IAM Role ARN for GitHub Actions Infrastructure Management (Terraform)"
  value       = aws_iam_role.github_infra_role.arn
}

output "github_deploy_role_arn" {
  description = "IAM Role ARN for GitHub Actions Application Deployment (Ansible SSM)"
  value       = aws_iam_role.github_deploy_role.arn
}

output "sns_alert_topic_arn" {
  description = "ARN of the SNS topic receiving CloudWatch infrastructure alerts"
  value       = aws_sns_topic.alerts.arn
}

output "ssm_connect_command" {
  description = "AWS CLI command to start secure shell session via SSM (No port 22 required)"
  value       = "aws ssm start-session --target ${aws_instance.app_server.id} --region ${var.aws_region}"
}
