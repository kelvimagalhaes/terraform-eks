output "cluster_name" {
  description = "Nome do cluster."
  value       = aws_eks_cluster.this.name
}

output "cluster_arn" {
  description = "ARN do cluster."
  value       = aws_eks_cluster.this.arn
}

output "cluster_endpoint" {
  description = "Endpoint da API do Kubernetes."
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_version" {
  description = "Versão do Kubernetes em execução."
  value       = aws_eks_cluster.this.version
}

output "cluster_certificate_authority_data" {
  description = "CA do cluster (base64), usada pelos providers kubernetes/helm."
  value       = aws_eks_cluster.this.certificate_authority[0].data
}

output "cluster_primary_security_group_id" {
  description = "SG primário criado pelo EKS (anexado às ENIs do control plane)."
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "node_security_group_id" {
  description = "SG compartilhado dos worker nodes (use nos node groups)."
  value       = aws_security_group.node.id
}

output "oidc_provider_arn" {
  description = "ARN do OIDC provider — insumo para criar roles IRSA."
  value       = aws_iam_openid_connect_provider.this.arn
}

output "oidc_issuer_url" {
  description = "URL do issuer OIDC do cluster."
  value       = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

output "kms_key_arn" {
  description = "ARN da chave KMS que criptografa os Secrets."
  value       = aws_kms_key.cluster.arn
}
