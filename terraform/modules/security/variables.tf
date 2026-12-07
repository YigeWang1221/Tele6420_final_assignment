variable "name" {
  description = "Name prefix for resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC the security groups belong to."
  type        = string
}

variable "admin_cidr_blocks" {
  description = "CIDRs allowed to SSH to the Nginx instance."
  type        = list(string)
}

variable "app_port" {
  description = "Port the Flask application listens on."
  type        = number
}
