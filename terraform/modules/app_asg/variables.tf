variable "name" {
  description = "Name prefix for resources."
  type        = string
}

variable "ami_id" {
  description = "Amazon Linux 2 AMI ID."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for Flask instances."
  type        = string
}

variable "key_name" {
  description = "EC2 key pair (SSH through the Nginx bastion)."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets the ASG launches into."
  type        = list(string)
}

variable "security_group_id" {
  description = "Application tier security group."
  type        = string
}

variable "target_group_arns" {
  description = "Internal ALB target group(s) to register instances with."
  type        = list(string)
}

variable "min_size" {
  description = "ASG minimum size."
  type        = number
}

variable "max_size" {
  description = "ASG maximum size."
  type        = number
}

variable "desired_capacity" {
  description = "ASG desired capacity at creation."
  type        = number
}

variable "scale_out_cpu_percent" {
  description = "Scale out when ASG average CPU is above this (%)."
  type        = number
}

variable "scale_in_cpu_percent" {
  description = "Scale in when ASG average CPU is below this (%)."
  type        = number
}

variable "scale_out_eval_minutes" {
  description = "Consecutive 1-minute periods above the threshold before scaling out."
  type        = number
}

variable "scale_in_eval_minutes" {
  description = "Consecutive 1-minute periods below the threshold before scaling in."
  type        = number
}

variable "scale_out_step" {
  description = "Instances added per scale-out action."
  type        = number
}

variable "scaling_cooldown" {
  description = "Seconds to wait after a scaling action before the next one."
  type        = number
}

variable "health_check_grace_period" {
  description = "Seconds before ELB health checks count (cloud-init + ansible-pull take a few minutes)."
  type        = number
  default     = 420
}

variable "instance_warmup" {
  description = "Seconds before a new instance's metrics count towards scaling."
  type        = number
  default     = 300
}

variable "app_port" {
  description = "Flask port."
  type        = number
}

variable "aws_region" {
  description = "Region, passed to ansible-pull for SSM lookups."
  type        = string
}

variable "ssm_prefix" {
  description = "SSM prefix holding DB settings."
  type        = string
}

variable "ssm_parameter_arns" {
  description = "SSM parameter ARNs the instances may read."
  type        = list(string)
}

variable "ansible_repo_url" {
  description = "Git URL ansible-pull clones."
  type        = string
}

variable "ansible_repo_branch" {
  description = "Branch ansible-pull checks out."
  type        = string
}
