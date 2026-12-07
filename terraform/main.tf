data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ssm_parameter" "al2_ami" {
  name = var.ami_ssm_parameter
}

locals {
  name       = var.project_name
  azs        = slice(data.aws_availability_zones.available.names, 0, 2)
  ami_id     = nonsensitive(data.aws_ssm_parameter.al2_ami.value)
  ssm_prefix = "/${var.project_name}"
}

# VPC, 2 public + 2 private subnets, Internet Gateway, NAT Gateway, route tables.
module "networking" {
  source = "./modules/networking"

  name                 = local.name
  vpc_cidr             = var.vpc_cidr
  azs                  = local.azs
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
}

# Security groups chained tier by tier: internet -> public ALB -> Nginx -> internal ALB -> Flask -> RDS.
module "security" {
  source = "./modules/security"

  name              = local.name
  vpc_id            = module.networking.vpc_id
  admin_cidr_blocks = var.admin_cidr_blocks
  app_port          = var.app_port
}

# Public ALB: internet -> Nginx frontend.
module "public_alb" {
  source = "./modules/alb"

  name              = "${local.name}-public"
  internal          = false
  vpc_id            = module.networking.vpc_id
  subnet_ids        = module.networking.public_subnet_ids
  security_group_id = module.security.public_alb_sg_id
  target_port       = 80
  health_check_path = "/nginx-health"
}

# Internal ALB: Nginx /api/ -> Flask ASG.
module "internal_alb" {
  source = "./modules/alb"

  name              = "${local.name}-app"
  internal          = true
  vpc_id            = module.networking.vpc_id
  subnet_ids        = module.networking.private_subnet_ids
  security_group_id = module.security.internal_alb_sg_id
  target_port       = var.app_port
  health_check_path = "/healthz"
}

# RDS MySQL in private subnets; connection details published to SSM Parameter Store.
module "database" {
  source = "./modules/database"

  name              = local.name
  subnet_ids        = module.networking.private_subnet_ids
  security_group_id = module.security.db_sg_id
  db_name           = var.db_name
  db_username       = var.db_username
  instance_class    = var.db_instance_class
  engine_version    = var.db_engine_version
  allocated_storage = var.db_allocated_storage
  ssm_prefix        = local.ssm_prefix
}

# Nginx EC2 instance (configured by Ansible push: ansible/site.yml).
module "frontend" {
  source = "./modules/frontend"

  name              = local.name
  ami_id            = local.ami_id
  instance_type     = var.frontend_instance_type
  key_name          = var.key_name
  subnet_id         = module.networking.public_subnet_ids[0]
  security_group_id = module.security.frontend_sg_id
  target_group_arn  = module.public_alb.target_group_arn
}

# Flask Auto Scaling Group (each instance configures itself with ansible-pull on boot).
module "app_asg" {
  source = "./modules/app_asg"

  name                   = local.name
  ami_id                 = local.ami_id
  instance_type          = var.app_instance_type
  key_name               = var.key_name
  subnet_ids             = module.networking.private_subnet_ids
  security_group_id      = module.security.app_sg_id
  target_group_arns      = [module.internal_alb.target_group_arn]
  min_size               = var.asg_min_size
  max_size               = var.asg_max_size
  desired_capacity       = var.asg_desired_capacity
  scale_out_cpu_percent  = var.scale_out_cpu_percent
  scale_in_cpu_percent   = var.scale_in_cpu_percent
  scale_out_eval_minutes = var.scale_out_eval_minutes
  scale_in_eval_minutes  = var.scale_in_eval_minutes
  scale_out_step         = var.scale_out_step
  scaling_cooldown       = var.scaling_cooldown
  app_port               = var.app_port
  aws_region             = var.aws_region
  ssm_prefix             = local.ssm_prefix
  ssm_parameter_arns     = module.database.ssm_parameter_arns
  ansible_repo_url       = var.ansible_repo_url
  ansible_repo_branch    = var.ansible_repo_branch

  # Instances need the DB parameters in SSM before ansible-pull runs.
  depends_on = [module.database]
}
