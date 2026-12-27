output "vpc_id" {
  value = module.network.vpc_id
}

output "subnet_id" {
  value = module.network.subnet_id
}

output "security_group_id" {
  value = module.network.security_group_id
}

output "instance_id" {
  value = module.compute.instance_id
}

output "web_url" {
  value = "http://${module.compute.public_ip}"
}

output "dashboard_name" {
  value = module.monitoring.dashboard_name
}