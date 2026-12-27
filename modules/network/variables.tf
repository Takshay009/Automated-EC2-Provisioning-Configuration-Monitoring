variable "project" {
  type = string
}

variable "environment" {
  type = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "allowed_http_cidr" {
  type        = string
  description = "Who may reach the web server on port 80"
  default     = "0.0.0.0/0"
}