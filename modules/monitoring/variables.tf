variable "project" {
  type        = string
  description = "Project prefix applied to resource names and tags"
}

variable "environment" {
  type        = string
  description = "Deployment environment name"
}

variable "region" {
  type        = string
  description = "AWS region for dashboard widgets"
}

variable "instance_id" {
  type        = string
  description = "ID of the EC2 instance to monitor"
}

variable "alert_email" {
  type        = string
  description = "Email address subscribed to the SNS alert topic"
}

variable "cpu_threshold" {
  type        = number
  description = "CPU utilization alarm threshold percentage"
  default     = 70
}

variable "disk_threshold" {
  type        = number
  description = "Root disk utilization alarm threshold percentage"
  default     = 80
}

variable "mem_threshold" {
  type        = number
  description = "Memory utilization alarm threshold percentage"
  default     = 80
}
