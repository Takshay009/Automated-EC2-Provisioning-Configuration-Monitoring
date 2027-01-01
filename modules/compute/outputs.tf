output "instance_id" {
  description = "ID of the EC2 web instance"
  value       = aws_instance.web.id
}

output "public_ip" {
  description = "Public IPv4 address of the EC2 web instance"
  value       = aws_instance.web.public_ip
}

output "log_group_nginx_error" {
  description = "CloudWatch log group name for nginx error logs"
  value       = aws_cloudwatch_log_group.nginx_error.name
}

output "log_group_cloud_init" {
  description = "CloudWatch log group name for cloud-init output logs"
  value       = aws_cloudwatch_log_group.cloud_init.name
}
