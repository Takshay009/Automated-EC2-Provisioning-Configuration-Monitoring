variable "project" {
  type        = string
  description = "Project prefix applied to resource names and tags"
}

variable "environment" {
  type        = string
  description = "Deployment environment name"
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
