terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]
}

data "aws_caller_identity" "current" {}

# Preserve Terraform addresses when renaming the original SmartCart resources.
moved {
  from = aws_vpc.smartcart
  to   = aws_vpc.equiprent
}

resource "aws_vpc" "equiprent" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "equiprent-vpc", Project = "EquipRent" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.equiprent.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  tags                    = { Name = "equiprent-public-subnet", Project = "EquipRent" }
}

resource "aws_internet_gateway" "internet" {
  vpc_id = aws_vpc.equiprent.id
  tags   = { Name = "equiprent-igw", Project = "EquipRent" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.equiprent.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.internet.id
  }
  tags = { Name = "equiprent-public-rt", Project = "EquipRent" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "web" {
  name_prefix = "equiprent-"
  description = "EquipRent Linux web instance"
  vpc_id      = aws_vpc.equiprent.id

  ingress {
    description = "SSH from approved CIDR"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.client_cidr]
  }
  ingress {
    description = "Public HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  # Add port 443 only after TLS is configured in Nginx.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "equiprent-linux-sg", Project = "EquipRent" }
}

data "aws_ami" "linux" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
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

resource "aws_instance" "web" {
  ami                         = data.aws_ami.linux.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = var.ec2_instance_profile != "" ? var.ec2_instance_profile : null
  key_name                    = var.ssh_key_name != "" ? var.ssh_key_name : null

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 30
    encrypted             = true
    delete_on_termination = true
  }
  user_data = file("${path.module}/bootstrap.sh")
  metadata_options {
    http_tokens = "required"
  }
  tags       = { Name = "equiprent-linux-vm", Project = "EquipRent" }
  depends_on = [aws_route_table_association.public]
}

resource "aws_s3_bucket" "artifacts" {
  for_each = toset(["artifacts", "recovery", "evidence"])
  bucket   = "${var.bucket_prefix}-${each.key}-${var.bucket_suffix}"
  tags     = { Name = "equiprent-${each.key}", Project = "EquipRent" }
}

resource "aws_s3_bucket_public_access_block" "artifacts" {
  for_each                = aws_s3_bucket.artifacts
  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "artifacts" {
  for_each = aws_s3_bucket.artifacts
  bucket   = each.value.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "artifacts" {
  for_each = aws_s3_bucket.artifacts
  bucket   = each.value.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

