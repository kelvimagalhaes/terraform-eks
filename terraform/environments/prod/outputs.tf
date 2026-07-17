output "cluster_name" {
  description = "Nome do cluster EKS."
  value       = module.eks.cluster_name
}

output "region" {
  description = "Região AWS do ambiente."
  value       = var.region
}

output "cluster_endpoint" {
  description = "Endpoint da API do Kubernetes."
  value       = module.eks.cluster_endpoint
}

output "oidc_provider_arn" {
  description = "ARN do OIDC provider — use para criar roles IRSA de aplicações."
  value       = module.eks.oidc_provider_arn
}

output "vpc_id" {
  description = "ID da VPC."
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Subnets privadas (nodes/pods)."
  value       = module.vpc.private_subnet_ids
}

output "configure_kubectl" {
  description = "Comando para configurar o kubectl."
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
}
