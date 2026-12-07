output "address" {
  value = aws_db_instance.this.address
}

output "port" {
  value = aws_db_instance.this.port
}

output "ssm_parameter_arns" {
  description = "ARNs the app instances may read."
  value       = concat([for p in aws_ssm_parameter.plain : p.arn], [aws_ssm_parameter.password.arn])
}
