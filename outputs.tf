output "vpc_id" {
  description = "ID of the provisioned VPC"
  value       = module.network.vpc_id
}

output "subnet_id" {
  description = "ID of the public subnet"
  value       = module.network.subnet_id
}

output "security_group_id" {
  description = "ID of the web security group"
  value       = module.network.security_group_id
}

output "instance_id" {
  description = "ID of the EC2 web instance"
  value       = module.compute.instance_id
}

output "web_url" {
  description = "HTTP URL for the nginx web page"
  value       = "http://${module.compute.public_ip}"
}

output "dashboard_name" {
  description = "Name of the CloudWatch dashboard"
  value       = module.monitoring.dashboard_name
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic used for alarm notifications"
  value       = module.monitoring.sns_topic_arn
}

output "log_group_nginx_error" {
  description = "CloudWatch log group name for nginx error logs"
  value       = module.compute.log_group_nginx_error
}

output "log_group_cloud_init" {
  description = "CloudWatch log group name for cloud-init output logs"
  value       = module.compute.log_group_cloud_init
}
