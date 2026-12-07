# RDS MySQL in the private subnets. The master password is generated here and
# published, with the other connection settings, to SSM Parameter Store. The
# Ansible app role reads it from there, so it never appears in user data or Git.

resource "random_password" "db" {
  length  = 24
  special = true
  # RDS forbids / @ " and space; also avoid $ ` ' \ so the value is safe in a shell-sourced env file.
  override_special = "!#%^&*()-_=+[]{}<>:?"
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-db-subnets"
  subnet_ids = var.subnet_ids
  tags       = { Name = "${var.name}-db-subnets" }
}

resource "aws_db_instance" "this" {
  identifier     = "${var.name}-mysql"
  engine         = "mysql"
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage = var.allocated_storage
  storage_type      = "gp2"
  storage_encrypted = true

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [var.security_group_id]
  publicly_accessible    = false
  multi_az               = false

  # Coursework settings: easy to destroy, no lingering snapshots or backup cost.
  backup_retention_period = 0
  skip_final_snapshot     = true
  deletion_protection     = false
  apply_immediately       = true

  tags = { Name = "${var.name}-mysql" }
}

locals {
  plain_parameters = {
    host     = aws_db_instance.this.address
    port     = tostring(aws_db_instance.this.port)
    name     = var.db_name
    username = var.db_username
  }
}

resource "aws_ssm_parameter" "plain" {
  for_each = local.plain_parameters

  name  = "${var.ssm_prefix}/db/${each.key}"
  type  = "String"
  value = each.value
}

resource "aws_ssm_parameter" "password" {
  name  = "${var.ssm_prefix}/db/password"
  type  = "SecureString"
  value = random_password.db.result
}
