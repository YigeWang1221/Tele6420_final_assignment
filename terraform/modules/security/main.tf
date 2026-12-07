# Security groups, each tier only accepting traffic from the tier in front of it:
#
#   internet --80/443--> public ALB --80/443--> Nginx --80--> internal ALB --app_port--> Flask --3306--> RDS
#   admin IP --22--> Nginx (bastion) --22--> Flask

resource "aws_security_group" "public_alb" {
  name_prefix = "${var.name}-public-alb-"
  description = "Public ALB: HTTP/HTTPS from the internet"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-public-alb-sg" }

  lifecycle { create_before_destroy = true }
}

resource "aws_security_group" "frontend" {
  name_prefix = "${var.name}-frontend-"
  description = "Nginx: HTTP/HTTPS from the public ALB, SSH from admin CIDRs"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-frontend-sg" }

  lifecycle { create_before_destroy = true }
}

resource "aws_security_group" "internal_alb" {
  name_prefix = "${var.name}-internal-alb-"
  description = "Internal ALB: HTTP from Nginx only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-internal-alb-sg" }

  lifecycle { create_before_destroy = true }
}

resource "aws_security_group" "app" {
  name_prefix = "${var.name}-app-"
  description = "Flask: app port from the internal ALB, SSH from the Nginx bastion"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-app-sg" }

  lifecycle { create_before_destroy = true }
}

resource "aws_security_group" "db" {
  name_prefix = "${var.name}-db-"
  description = "RDS MySQL: 3306 from the application tier only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-db-sg" }

  lifecycle { create_before_destroy = true }
}

# ---------- Ingress ----------
resource "aws_vpc_security_group_ingress_rule" "public_alb_web" {
  for_each = toset(["80", "443"])

  security_group_id = aws_security_group.public_alb.id
  description       = "Web traffic from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

resource "aws_vpc_security_group_ingress_rule" "frontend_web" {
  for_each = toset(["80", "443"])

  security_group_id            = aws_security_group.frontend.id
  description                  = "Web traffic from the public ALB"
  referenced_security_group_id = aws_security_group.public_alb.id
  ip_protocol                  = "tcp"
  from_port                    = tonumber(each.value)
  to_port                      = tonumber(each.value)
}

resource "aws_vpc_security_group_ingress_rule" "frontend_ssh" {
  for_each = toset(var.admin_cidr_blocks)

  security_group_id = aws_security_group.frontend.id
  description       = "SSH for Ansible from admin network"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "internal_alb_http" {
  security_group_id            = aws_security_group.internal_alb.id
  description                  = "API traffic proxied by Nginx"
  referenced_security_group_id = aws_security_group.frontend.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_vpc_security_group_ingress_rule" "app_http" {
  security_group_id            = aws_security_group.app.id
  description                  = "Flask traffic and health checks from the internal ALB"
  referenced_security_group_id = aws_security_group.internal_alb.id
  ip_protocol                  = "tcp"
  from_port                    = var.app_port
  to_port                      = var.app_port
}

resource "aws_vpc_security_group_ingress_rule" "app_ssh" {
  security_group_id            = aws_security_group.app.id
  description                  = "SSH via the Nginx bastion (Ansible push mode)"
  referenced_security_group_id = aws_security_group.frontend.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
}

resource "aws_vpc_security_group_ingress_rule" "db_mysql" {
  security_group_id            = aws_security_group.db.id
  description                  = "MySQL from application tier instances only"
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}

# ---------- Egress (all outbound) ----------
locals {
  all_sgs = {
    public_alb   = aws_security_group.public_alb.id
    frontend     = aws_security_group.frontend.id
    internal_alb = aws_security_group.internal_alb.id
    app          = aws_security_group.app.id
    db           = aws_security_group.db.id
  }
}

resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = local.all_sgs

  security_group_id = each.value
  description       = "All outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
