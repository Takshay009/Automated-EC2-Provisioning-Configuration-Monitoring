variable "project" {
  type        = string
  description = "Project prefix applied to resource names and tags"
}

variable "environment" {
  type        = string
  description = "Deployment environment name"
}

variable "subnet_id" {
  type        = string
  description = "ID of the subnet where the EC2 instance is launched"
}

variable "security_group_id" {
  type        = string
  description = "ID of the security group attached to the EC2 instance"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t3.micro"
}

variable "root_volume_size" {
  type        = number
  description = "Encrypted gp3 root volume size in GiB"
  default     = 8
}

variable "log_retention_days" {
  type        = number
  description = "Retention period in days for CloudWatch log groups"
  default     = 14
}
