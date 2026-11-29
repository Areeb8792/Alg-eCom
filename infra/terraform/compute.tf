# ==============================================================================
# Algions Platform — EC2 Compute & Elastic Ingress
# Amazon Linux 2023 with IMDSv2 enforcement and minimal bootstrap.
# ==============================================================================

# Dynamic AMI Resolution for Amazon Linux 2023
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

# Primary Application Host (Single Instance, Cost-Conscious Architecture)
resource "aws_instance" "app_server" {
  ami                  = data.aws_ami.amazon_linux.id
  instance_type        = var.instance_type
  subnet_id            = aws_subnet.public.id
  iam_instance_profile = aws_iam_instance_profile.ec2_instance_profile.name

  vpc_security_group_ids = [
    aws_security_group.web_sg.id
  ]

  # Enforce IMDSv2 (Session-oriented token authentication, blocks SSRF credential theft)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  # Cost Protection: Enforce Standard burstable CPU credits to eliminate unexpected surplus charges
  credit_specification {
    cpu_credits = "standard"
  }

  root_block_device {
    volume_size           = var.root_volume_size
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true

    tags = {
      Name = "${var.app_name}-${var.environment}-root-volume"
    }
  }

  # Minimal User Data: Only prepares SSM Agent, Python3, and AWS CLI for Ansible connectivity.
  # Docker installation, OS configuration, and app setup are orchestrated by Ansible.
  user_data = <<-EOF
              #!/bin/bash
              set -Eeuo pipefail
              dnf check-update -y || true
              dnf install -y python3 python3-pip amazon-ssm-agent awscli
              systemctl enable --now amazon-ssm-agent
              EOF

  tags = {
    Name        = "${var.app_name}-${var.environment}-server"
    Application = var.app_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }

  lifecycle {
    ignore_changes = [
      ami,
      user_data
    ]
  }
}

# Elastic IP for Stable Public Ingress (Preserves DNS on EC2 Stop/Start/Rebuild)
resource "aws_eip" "app_eip" {
  instance = aws_instance.app_server.id
  domain   = "vpc"

  tags = {
    Name = "${var.app_name}-${var.environment}-eip"
  }

  depends_on = [aws_internet_gateway.gw]
}
