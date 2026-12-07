variable "name" {
  description = "Name prefix for resources."
  type        = string
}

variable "ami_id" {
  description = "Amazon Linux 2 AMI ID."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
}

variable "key_name" {
  description = "EC2 key pair for SSH."
  type        = string
}

variable "subnet_id" {
  description = "Public subnet for the instance."
  type        = string
}

variable "security_group_id" {
  description = "Frontend security group."
  type        = string
}

variable "target_group_arn" {
  description = "Public ALB target group to register with."
  type        = string
}
