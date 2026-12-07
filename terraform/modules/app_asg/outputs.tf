output "asg_name" {
  value = aws_autoscaling_group.app.name
}

output "launch_template_id" {
  value = aws_launch_template.app.id
}

output "instance_ids" {
  value = data.aws_instances.app.ids
}

output "instance_private_ips" {
  value = data.aws_instances.app.private_ips
}
