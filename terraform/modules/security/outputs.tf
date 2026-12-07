output "public_alb_sg_id" {
  value = aws_security_group.public_alb.id
}

output "frontend_sg_id" {
  value = aws_security_group.frontend.id
}

output "internal_alb_sg_id" {
  value = aws_security_group.internal_alb.id
}

output "app_sg_id" {
  value = aws_security_group.app.id
}

output "db_sg_id" {
  value = aws_security_group.db.id
}
