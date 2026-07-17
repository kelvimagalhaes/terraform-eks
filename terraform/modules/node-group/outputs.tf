output "node_group_arn" {
  description = "ARN do node group."
  value       = aws_eks_node_group.this.arn
}

output "node_group_name" {
  description = "Nome do node group."
  value       = aws_eks_node_group.this.node_group_name
}

output "node_role_arn" {
  description = "ARN da IAM role dos nodes."
  value       = aws_iam_role.node.arn
}

output "node_role_name" {
  description = "Nome da IAM role dos nodes."
  value       = aws_iam_role.node.name
}

output "autoscaling_group_names" {
  description = "Nomes dos Auto Scaling Groups criados pelo node group."
  value       = flatten([for r in aws_eks_node_group.this.resources : [for asg in r.autoscaling_groups : asg.name]])
}
