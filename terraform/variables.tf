# ---------- General ----------
variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile to use (null = default credential chain)."
  type        = string
  default     = null
}

variable "project_name" {
  description = "Prefix for resource names. Keep it short: ALB names are limited to 32 characters."
  type        = string
  default     = "capstone"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,15}$", var.project_name))
    error_message = "project_name must be 2-16 chars of lowercase letters, digits or hyphens."
  }
}

# ---------- Networking ----------
variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Two public subnets (ALB, Nginx, NAT Gateway), one per AZ."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Two private subnets (internal ALB, Flask ASG, RDS), one per AZ."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "admin_cidr_blocks" {
  description = "CIDRs allowed to SSH to the Nginx instance. Leave empty to auto-detect your current public IP (/32) on every plan/apply."
  type        = list(string)
  default     = []
}

# ---------- Compute ----------
variable "ami_ssm_parameter" {
  description = "Public SSM parameter that resolves to the latest Amazon Linux 2 AMI."
  type        = string
  default     = "/aws/service/ami-amazon-linux-latest/amzn2-ami-hvm-x86_64-gp2"
}

variable "key_name" {
  description = "Existing EC2 key pair name used by Ansible over SSH."
  type        = string
}

variable "frontend_instance_type" {
  description = "Instance type for the Nginx frontend."
  type        = string
  default     = "t3.micro"
}

variable "app_instance_type" {
  description = "Instance type for the Flask application tier."
  type        = string
  default     = "t3.micro"
}

variable "app_port" {
  description = "Port Gunicorn/Flask listens on."
  type        = number
  default     = 5000
}

variable "asg_min_size" {
  description = "Minimum number of Flask instances."
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximum number of Flask instances."
  type        = number
  default     = 6
}

variable "asg_desired_capacity" {
  description = "Desired number of Flask instances at launch."
  type        = number
  default     = 2
}

variable "scale_out_cpu_percent" {
  description = "Scale out when ASG average CPU (%) is above this. Low on purpose: GET /items is light, CSYE6225 load stayed in single digits."
  type        = number
  default     = 8
}

variable "scale_in_cpu_percent" {
  description = "Scale in when ASG average CPU (%) is below this. Idle instances sit around 1-2%."
  type        = number
  default     = 3

  validation {
    condition     = var.scale_in_cpu_percent < var.scale_out_cpu_percent
    error_message = "scale_in_cpu_percent must be lower than scale_out_cpu_percent, or the ASG will flap."
  }
}

variable "scale_out_eval_minutes" {
  description = "Minutes CPU must stay above the scale-out threshold before adding instances."
  type        = number
  default     = 2
}

variable "scale_in_eval_minutes" {
  description = "Minutes CPU must stay below the scale-in threshold before removing an instance."
  type        = number
  default     = 2
}

variable "scale_out_step" {
  description = "Instances added per scale-out action."
  type        = number
  default     = 1
}

variable "scaling_cooldown" {
  description = "Seconds between scaling actions (lets new instances boot and report CPU)."
  type        = number
  default     = 120
}

# ---------- ansible-pull (app tier self-configuration) ----------
variable "ansible_repo_url" {
  description = "Git URL of THIS repository; new ASG instances run ansible-pull against it."
  type        = string
}

variable "ansible_repo_branch" {
  description = "Branch ansible-pull checks out."
  type        = string
  default     = "main"
}

# ---------- Database ----------
variable "db_name" {
  description = "Database name (the spec requires 'capstone')."
  type        = string
  default     = "capstone"
}

variable "db_username" {
  description = "RDS master username."
  type        = string
  default     = "capstone_admin"
}

variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"
}

variable "db_engine_version" {
  description = "MySQL major version. 8.4 avoids RDS Extended Support charges that apply to 8.0 after July 2026."
  type        = string
  default     = "8.4"
}

variable "db_allocated_storage" {
  description = "RDS storage in GiB."
  type        = number
  default     = 20
}
