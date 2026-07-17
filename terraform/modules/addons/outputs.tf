output "vpc_cni_addon_version" {
  description = "Versão instalada do add-on vpc-cni."
  value       = aws_eks_addon.vpc_cni.addon_version
}

output "coredns_addon_version" {
  description = "Versão instalada do add-on coredns."
  value       = aws_eks_addon.coredns.addon_version
}

output "ebs_csi_addon_version" {
  description = "Versão instalada do add-on aws-ebs-csi-driver."
  value       = aws_eks_addon.ebs_csi.addon_version
}

output "ebs_csi_role_arn" {
  description = "ARN da role IRSA do EBS CSI Driver."
  value       = module.ebs_csi_irsa.role_arn
}

output "alb_controller_role_arn" {
  description = "ARN da role IRSA do AWS Load Balancer Controller (null se desabilitado)."
  value       = var.enable_alb_controller ? module.alb_controller_irsa[0].role_arn : null
}

output "cluster_autoscaler_role_arn" {
  description = "ARN da role IRSA do Cluster Autoscaler (null se desabilitado)."
  value       = var.enable_cluster_autoscaler ? module.cluster_autoscaler_irsa[0].role_arn : null
}
