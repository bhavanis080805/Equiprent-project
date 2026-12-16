output "account_id" {
  value = data.aws_caller_identity.current.account_id
}
output "ec2_instance_id" {
  value = aws_instance.web.id
}
output "ec2_public_ip" {
  value = aws_instance.web.public_ip
}
output "website_url" {
  value = "http://${aws_instance.web.public_ip}"
}
output "vpc_id" {
  value = aws_vpc.equiprent.id
}
output "subnet_id" {
  value = aws_subnet.public.id
}
output "s3_bucket_names" {
  value = { for name, bucket in aws_s3_bucket.artifacts : name => bucket.bucket }
}
output "ec2_instance_profile" {
  value = var.ec2_instance_profile
}
