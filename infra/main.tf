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
  region = var.region
}

data "aws_caller_identity" "current" {}

check "account_id_matches" {
  assert {
    condition     = data.aws_caller_identity.current.account_id == var.account_id
    error_message = "Authenticated AWS account does not match account_id."
  }
}

# All input variables are declared in this main.tf file.
variable "account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "AWS account ID must contain exactly 12 digits."
  }
}
variable "region" {
  type    = string
  default = "ap-south-1"
}
variable "client_cidr" {
  type = string
  validation {
    condition     = can(cidrhost(var.client_cidr, 0))
    error_message = "Enter a valid CIDR such as 203.0.113.5/32."
  }
}
variable "bucket_prefix" {
  type = string
}
variable "github_repo" {
  type = string
}
variable "github_oidc_subject" {
  type    = string
  default = ""
}
variable "create_github_oidc" {
  type    = bool
  default = true
}
variable "instance_type" {
  type    = string
  default = "t3.medium"
}
variable "ssh_key_name" {
  type    = string
  default = ""
}

resource "aws_vpc" "smartcart" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = { Name = "smartcart-vpc", Project = "SmartCart" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.smartcart.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  tags = { Name = "smartcart-public-subnet", Project = "SmartCart" }
}

resource "aws_internet_gateway" "internet" {
  vpc_id = aws_vpc.smartcart.id
  tags   = { Name = "smartcart-igw", Project = "SmartCart" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.smartcart.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.internet.id
  }
  tags = { Name = "smartcart-public-rt", Project = "SmartCart" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "web" {
  name_prefix = "smartcart-"
  description = "SmartCart Linux web instance"
  vpc_id      = aws_vpc.smartcart.id
  ingress {
    description = "SSH from approved IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.client_cidr]
  }
  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "smartcart-linux-sg", Project = "SmartCart" }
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

resource "aws_s3_bucket" "artifacts" {
  for_each = toset(["releases", "recovery", "evidence"])
  bucket   = "${var.bucket_prefix}-${each.key}"
  tags     = { Name = "smartcart-${each.key}", Project = "SmartCart" }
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

resource "aws_iam_role" "ec2_role" {
  name = "smartcart-ec2-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
  tags = { Project = "SmartCart" }
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "ec2_s3" {
  name = "smartcart-ec2-s3-access"
  role = aws_iam_role.ec2_role.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["s3:ListBucket"], Resource = [for b in aws_s3_bucket.artifacts : b.arn] },
      { Effect = "Allow", Action = ["s3:GetObject", "s3:PutObject"], Resource = [for b in aws_s3_bucket.artifacts : "${b.arn}/*"] }
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "smartcart-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

resource "aws_instance" "web" {
  ami                         = data.aws_ami.linux.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_profile.name
  key_name                    = var.ssh_key_name != "" ? var.ssh_key_name : null

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 30
    encrypted             = true
    delete_on_termination = true
  }

  user_data = <<-EOF
    #!/bin/bash
    set -e
    dnf install -y nginx
    cat > /usr/share/nginx/html/index.html <<'HTML'
    <!DOCTYPE html>
    <html><head><title>SmartCart</title></head>
    <body><h1>Welcome to SmartCart!</h1><p>Linux EC2 deployment successful.</p></body></html>
    HTML
    systemctl enable --now nginx
  EOF

  metadata_options {
    http_tokens = "required"
  }
  tags = { Name = "smartcart-linux-vm", Project = "SmartCart" }
  depends_on = [aws_route_table_association.public, aws_iam_role_policy_attachment.ssm, aws_iam_role_policy.ec2_s3]
}

# Set false when the account already has the global GitHub OIDC provider.
data "aws_iam_openid_connect_provider" "existing_github" {
  count = var.create_github_oidc ? 0 : 1
  url   = "https://token.actions.githubusercontent.com"
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_github_oidc ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  tags           = { Name = "smartcart-github-oidc", Project = "SmartCart" }
}

locals {
  github_provider_arn = var.create_github_oidc ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.existing_github[0].arn
}

resource "aws_iam_role" "github_actions" {
  count = var.github_oidc_subject != "" ? 1 : 0
  name  = "smartcart-github-actions-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { Federated = local.github_provider_arn }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = { StringEquals = {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = var.github_oidc_subject
      } }
    }]
  })
  tags = { Name = "smartcart-github-actions", Project = "SmartCart", Repo = var.github_repo }
}

resource "aws_iam_role_policy" "github_s3" {
  count = var.github_oidc_subject != "" ? 1 : 0
  name  = "smartcart-github-s3-deployment"
  role  = aws_iam_role.github_actions[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["s3:ListBucket"], Resource = [for b in aws_s3_bucket.artifacts : b.arn] },
      { Effect = "Allow", Action = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"], Resource = [for b in aws_s3_bucket.artifacts : "${b.arn}/*"] }
    ]
  })
}

output "account_id" { value = data.aws_caller_identity.current.account_id }
output "ec2_instance_id" { value = aws_instance.web.id }
output "ec2_public_ip" { value = aws_instance.web.public_ip }
output "website_url" { value = "http://${aws_instance.web.public_ip}" }
output "vpc_id" { value = aws_vpc.smartcart.id }
output "subnet_id" { value = aws_subnet.public.id }
output "s3_bucket_names" { value = { for name, bucket in aws_s3_bucket.artifacts : name => bucket.bucket } }
output "ec2_instance_profile" { value = aws_iam_instance_profile.ec2_profile.name }
output "github_role_arn" { value = try(aws_iam_role.github_actions[0].arn, null) }
