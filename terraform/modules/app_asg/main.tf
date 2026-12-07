# Flask application tier: Launch Template + Auto Scaling Group + CPU alarm scaling policies.
#
# Every instance the ASG launches (including ones added during scale-out) runs
# templates/user_data.sh.tftpl via cloud-init: it installs Python, Git and
# Ansible, then runs ansible-pull with ansible/local_app.yml from this repo, so
# new instances configure themselves without anyone running Ansible by hand.

# ---------- IAM: read DB settings from SSM, allow Session Manager and CloudWatch agent ----------
data "aws_iam_policy_document" "assume_ec2" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name_prefix        = "${var.name}-app-"
  assume_role_policy = data.aws_iam_policy_document.assume_ec2.json
}

data "aws_iam_policy_document" "read_db_params" {
  statement {
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = var.ssm_parameter_arns
  }
}

resource "aws_iam_role_policy" "read_db_params" {
  name   = "read-db-parameters"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.read_db_params.json
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_instance_profile" "app" {
  name_prefix = "${var.name}-app-"
  role        = aws_iam_role.app.name
}

# ---------- Launch Template ----------
resource "aws_launch_template" "app" {
  name_prefix   = "${var.name}-app-"
  image_id      = var.ami_id
  instance_type = var.instance_type
  key_name      = var.key_name

  iam_instance_profile {
    arn = aws_iam_instance_profile.app.arn
  }

  vpc_security_group_ids = [var.security_group_id]

  user_data = base64encode(templatefile("${path.module}/templates/user_data.sh.tftpl", {
    aws_region          = var.aws_region
    ssm_prefix          = var.ssm_prefix
    app_port            = var.app_port
    ansible_repo_url    = var.ansible_repo_url
    ansible_repo_branch = var.ansible_repo_branch
    ansible_playbook    = "ansible/local_app.yml"
  }))

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  monitoring {
    enabled = true # 1-minute EC2 metrics so scaling reacts faster
  }

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${var.name}-flask", Role = "app" }
  }
}

# ---------- Auto Scaling Group ----------
resource "aws_autoscaling_group" "app" {
  name_prefix         = "${var.name}-app-"
  min_size            = var.min_size
  max_size            = var.max_size
  desired_capacity    = var.desired_capacity
  vpc_zone_identifier = var.subnet_ids
  target_group_arns   = var.target_group_arns

  # Use the ALB health check, and give cloud-init + ansible-pull time to finish first.
  health_check_type         = "ELB"
  health_check_grace_period = var.health_check_grace_period
  default_instance_warmup   = var.instance_warmup

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  # Replace instances gradually when the launch template changes.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  enabled_metrics = [
    "GroupMinSize", "GroupMaxSize", "GroupDesiredCapacity",
    "GroupInServiceInstances", "GroupPendingInstances", "GroupTerminatingInstances", "GroupTotalInstances",
  ]

  tag {
    key                 = "Name"
    value               = "${var.name}-flask"
    propagate_at_launch = true
  }

  lifecycle {
    # Scaling changes desired capacity at runtime; don't fight it on the next apply.
    ignore_changes = [desired_capacity]
  }
}

# ---------- Scaling policies + CloudWatch alarms ----------
# Simple scaling driven by our own alarms (same pattern as CSYE6225).
# Target tracking was not used: its AWS-managed scale-in alarm needs ~15 minutes
# of low CPU and cannot be tuned. With these alarms (1-minute periods, detailed
# monitoring enabled on the launch template):
#   scale out: average CPU > scale_out_cpu_percent for scale_out_eval_minutes -> +1 instance
#   scale in:  average CPU < scale_in_cpu_percent  for scale_in_eval_minutes  -> -1 instance
resource "aws_autoscaling_policy" "scale_out" {
  name                   = "${var.name}-scale-out"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "SimpleScaling"
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = var.scale_out_step
  cooldown               = var.scaling_cooldown
}

resource "aws_autoscaling_policy" "scale_in" {
  name                   = "${var.name}-scale-in"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "SimpleScaling"
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = -1
  cooldown               = var.scaling_cooldown
}

resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.name}-app-cpu-high"
  alarm_description   = "Scale out: ASG average CPU > ${var.scale_out_cpu_percent}% for ${var.scale_out_eval_minutes} min"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = var.scale_out_eval_minutes
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.scale_out_cpu_percent
  alarm_actions       = [aws_autoscaling_policy.scale_out.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.app.name
  }
}

resource "aws_cloudwatch_metric_alarm" "cpu_low" {
  alarm_name          = "${var.name}-app-cpu-low"
  alarm_description   = "Scale in: ASG average CPU < ${var.scale_in_cpu_percent}% for ${var.scale_in_eval_minutes} min"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = var.scale_in_eval_minutes
  comparison_operator = "LessThanThreshold"
  threshold           = var.scale_in_cpu_percent
  alarm_actions       = [aws_autoscaling_policy.scale_in.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.app.name
  }
}

# ---------- Running instances (for outputs and the generated inventory) ----------
data "aws_instances" "app" {
  instance_tags = {
    "aws:autoscaling:groupName" = aws_autoscaling_group.app.name
  }
  instance_state_names = ["running"]
}
