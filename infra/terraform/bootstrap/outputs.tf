output "terraform_state_bucket" {
  description = "Globally unique S3 bucket name created for Terraform remote state"
  value       = aws_s3_bucket.terraform_state.bucket
}

output "terraform_state_bucket_arn" {
  description = "ARN of the Terraform remote state bucket"
  value       = aws_s3_bucket.terraform_state.arn
}

output "aws_region" {
  description = "AWS Region where the state bucket resides"
  value       = var.aws_region
}

output "backend_config_init_command" {
  description = "Command to initialize the primary Terraform infrastructure with this state bucket"
  value       = "terraform init -backend-config=\"bucket=${aws_s3_bucket.terraform_state.bucket}\" -backend-config=\"region=${var.aws_region}\" -backend-config=\"key=ecommerce/${var.environment}.tfstate\" -backend-config=\"use_lockfile=true\""
}
