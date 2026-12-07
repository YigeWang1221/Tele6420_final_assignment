variable "name" {
  description = "Name prefix for resources."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
}

variable "azs" {
  description = "Availability zones, one per subnet pair."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDRs of the public subnets."
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_cidrs) == 2
    error_message = "The spec requires exactly 2 public subnets."
  }
}

variable "private_subnet_cidrs" {
  description = "CIDRs of the private subnets."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_cidrs) == 2
    error_message = "The spec requires exactly 2 private subnets."
  }
}
