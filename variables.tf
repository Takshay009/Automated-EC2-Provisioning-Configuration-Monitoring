variable "project" {
  type    = string
  default = "ec2-monitoring"
}

variable "environment" {
  type = string
}

variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "alert_email" {
  type        = string
  description = "Email address that receives alarm notifications"
}