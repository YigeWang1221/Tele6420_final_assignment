output "alb_dns_name" {
  description = "Public ALB DNS name: the entry point of the application."
  value       = module.public_alb.dns_name
}

output "app_url" {
  description = "Open this in a browser; the API is at <app_url>/api/items."
  value       = "http://${module.public_alb.dns_name}"
}

output "internal_alb_dns_name" {
  description = "Internal ALB in front of the Flask ASG (Nginx proxies /api/ here)."
  value       = module.internal_alb.dns_name
}

output "frontend_public_ip" {
  description = "Public IP of the Nginx instance (SSH / Ansible, also the bastion for the app tier)."
  value       = module.frontend.public_ip
}

output "app_asg_name" {
  description = "Name of the Flask Auto Scaling Group."
  value       = module.app_asg.asg_name
}

output "app_instance_ids" {
  description = "Running Flask instances. Run `terraform apply -refresh-only` after scaling to update."
  value       = module.app_asg.instance_ids
}

output "app_instance_private_ips" {
  description = "Private IPs of running Flask instances (used for the generated Ansible inventory)."
  value       = module.app_asg.instance_private_ips
}

output "rds_endpoint" {
  description = "RDS MySQL hostname."
  value       = module.database.address
}

output "ssm_parameter_prefix" {
  description = "Prefix of the SSM parameters holding the DB connection settings."
  value       = local.ssm_prefix
}

output "admin_cidr_blocks" {
  description = "Source CIDRs currently allowed to SSH to Nginx (auto-detected unless set)."
  value       = local.admin_cidr_blocks
}

output "aws_region" {
  description = "Region the stack is deployed in."
  value       = var.aws_region
}

output "vpc_id" {
  value = module.networking.vpc_id
}

output "public_subnet_ids" {
  value = module.networking.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.networking.private_subnet_ids
}
