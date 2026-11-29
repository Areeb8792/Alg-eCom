# ==============================================================================
# Algions Platform — Dedicated VPC & Network Architecture
# Zero public SSH exposure (Port 22 denied). Ingress restricted to 80/443.
# ==============================================================================

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.app_name}-${var.environment}-vpc"
  }
}

# Internet Gateway for Public Outbound & Inbound Traffic
resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.app_name}-${var.environment}-igw"
  }
}

# Dynamic Availability Zones in the Target Region
data "aws_availability_zones" "available" {
  state = "available"
}

# Public Subnet in Primary Availability Zone
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.app_name}-${var.environment}-public-subnet-a"
    Tier = "Public"
  }
}

# Route Table for Public Subnet (Default 0.0.0.0/0 to Internet Gateway)
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }

  tags = {
    Name = "${var.app_name}-${var.environment}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Security Group: HTTP (80) and HTTPS (443) Only
# SSH (port 22) is deliberately NOT exposed to the internet.
# Remote administration is performed via AWS Systems Manager Session Manager.
resource "aws_security_group" "web_sg" {
  name        = "${var.app_name}-${var.environment}-web-sg"
  description = "Allow inbound HTTPS/HTTP and deny raw database and SSH exposure"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Allow inbound HTTPS traffic"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.allowed_ingress_cidrs
  }

  ingress {
    description = "Allow inbound HTTP traffic (for redirect to HTTPS)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.allowed_ingress_cidrs
  }

  egress {
    description = "Allow all outbound traffic for OS updates, GHCR images, and AWS APIs"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.app_name}-${var.environment}-web-sg"
  }
}
