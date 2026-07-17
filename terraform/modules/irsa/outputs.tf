output "role_arn" {
  description = "ARN da role — use na annotation eks.amazonaws.com/role-arn da service account."
  value       = aws_iam_role.this.arn
}

output "role_name" {
  description = "Nome da role."
  value       = aws_iam_role.this.name
}
