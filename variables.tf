variable "project" {
  type        = string
  description = "Project prefix applied to resource names and tags"
  default     = "ec2-monitoring"
}

variable "environment" {
  type        = string
  description = "Deployment environment name (for example dev, staging, prod)"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.environment))
    error_message = "environment must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "region" {
  type        = string
  description = "AWS region to deploy into"
  default     = "ap-south-1"
}

variable "alert_email" {
  type        = string
  description = "Email address that receives alarm notifications"
  sensitive   = true

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "alert_email must be a valid email address."
  }
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

variable "subnet_cidr" {
  type        = string
  description = "CIDR block for the public subnet"
  default     = "10.0.1.0/24"
}

variable "allowed_http_cidr" {
  type        = string
  description = "CIDR block allowed to reach the web server on port 80"
  default     = "0.0.0.0/0"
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

  validation {
    condition     = var.root_volume_size >= 8
    error_message = "root_volume_size must be at least 8 GiB."
  }
}

variable "cpu_threshold" {
  type        = number
  description = "CPU utilization alarm threshold percentage"
  default     = 70

  validation {
    condition     = var.cpu_threshold >= 1 && var.cpu_threshold <= 100
    error_message = "cpu_threshold must be between 1 and 100."
  }
}

variable "disk_threshold" {
  type        = number
  description = "Root disk utilization alarm threshold percentage"
  default     = 80

  validation {
    condition     = var.disk_threshold >= 1 && var.disk_threshold <= 100
    error_message = "disk_threshold must be between 1 and 100."
  }
}

variable "mem_threshold" {
  type        = number
  description = "Memory utilization alarm threshold percentage"
  default     = 80

  validation {
    condition     = var.mem_threshold >= 1 && var.mem_threshold <= 100
    error_message = "mem_threshold must be between 1 and 100."
  }
}

variable "log_retention_days" {
  type        = number
  description = "Retention period in days for CloudWatch log groups"
  default     = 14

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365], var.log_retention_days)
    error_message = "log_retention_days must be a valid CloudWatch Logs retention period."
  }
}
