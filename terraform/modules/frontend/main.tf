# Single Nginx EC2 instance in a public subnet, registered behind the public ALB.
# Nginx itself is installed and configured by Ansible (roles/frontend), not here.

resource "aws_instance" "nginx" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name               = var.key_name
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]

  # Only prepares Python 3.8 so a modern Ansible controller can manage the host.
  user_data = <<-EOT
    #!/bin/bash
    set -euxo pipefail
    amazon-linux-extras install -y python3.8
  EOT

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.name}-nginx", Role = "frontend" }
}

resource "aws_lb_target_group_attachment" "nginx" {
  target_group_arn = var.target_group_arn
  target_id        = aws_instance.nginx.id
  port             = 80
}
