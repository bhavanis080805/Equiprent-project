variable "account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "Account ID must contain exactly 12 digits."
  }
}
variable "region" {
  type    = string
  default = "ap-south-1"
}
variable "client_cidr" {
  type = string
  validation {
    condition     = can(cidrhost(var.client_cidr, 0)) && var.client_cidr != "0.0.0.0/0"
    error_message = "Use an approved restricted CIDR, such as 203.0.113.5/32."
  }
}
variable "bucket_prefix" {
  description = "Example: equiprent-team03 (must be globally unique with suffix)"
  type        = string
}
variable "bucket_suffix" {
  type = string
}
variable "instance_type" {
  type    = string
  default = "t3.medium"
}
variable "ssh_key_name" {
  type    = string
  default = ""
}
variable "ec2_instance_profile" {
  description = "Approved existing EC2 instance profile; leave empty for SSH-only deployment."
  type        = string
  default     = ""
}
