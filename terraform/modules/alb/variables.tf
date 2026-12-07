variable "name" {
  description = "ALB name (the target group gets a -tg suffix)."
  type        = string

  validation {
    condition     = length(var.name) <= 29
    error_message = "ALB name must be at most 29 characters so '<name>-tg' fits the 32-character limit."
  }
}

variable "internal" {
  description = "true for an internal ALB, false for internet-facing."
  type        = bool
}

variable "vpc_id" {
  description = "VPC for the target group."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets the ALB is placed in (at least two AZs)."
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group attached to the ALB."
  type        = string
}

variable "target_port" {
  description = "Port the targets listen on."
  type        = number
}

variable "health_check_path" {
  description = "HTTP path the target group health check requests."
  type        = string
}
