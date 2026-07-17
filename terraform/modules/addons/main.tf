# ==============================================================================
# EKS Managed Add-ons
#
# vpc-cni, kube-proxy e coredns são instalados por padrão pelo EKS em versão
# "default". Gerenciá-los como aws_eks_addon permite:
#   - fixar/atualizar versões de forma controlada e auditável;
#   - associar IRSA (ex.: vpc-cni deixa de depender da role do node);
#   - receber configuração declarativa (configuration_values).
#
# resolve_conflicts_on_create = OVERWRITE adota a instalação default existente.
# ==============================================================================

data "aws_partition" "current" {}

locals {
  managed_policies = "arn:${data.aws_partition.current.partition}:iam::aws:policy"
}

# Resolve a versão mais recente compatível com a versão do cluster.
data "aws_eks_addon_version" "this" {
  for_each = toset([
    "vpc-cni",
    "kube-proxy",
    "coredns",
    "aws-ebs-csi-driver",
  ])

  addon_name         = each.value
  kubernetes_version = var.cluster_version
  most_recent        = true
}

# ------------------------------------------------------------------------------
# VPC CNI — com IRSA (menor privilégio: a role do node não carrega permissões
# de rede; apenas o DaemonSet aws-node pode gerenciar ENIs/IPs).
# ------------------------------------------------------------------------------
module "vpc_cni_irsa" {
  source = "../irsa"

  role_name                  = "${var.cluster_name}-vpc-cni"
  oidc_provider_arn          = var.oidc_provider_arn
  namespace_service_accounts = ["kube-system:aws-node"]

  policy_arns = {
    cni = "${local.managed_policies}/AmazonEKS_CNI_Policy"
  }

  tags = var.tags
}

resource "aws_eks_addon" "vpc_cni" {
  cluster_name                = var.cluster_name
  addon_name                  = "vpc-cni"
  addon_version               = data.aws_eks_addon_version.this["vpc-cni"].version
  service_account_role_arn    = module.vpc_cni_irsa.role_arn
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  tags = var.tags
}

# ------------------------------------------------------------------------------
# kube-proxy e CoreDNS
# ------------------------------------------------------------------------------
resource "aws_eks_addon" "kube_proxy" {
  cluster_name                = var.cluster_name
  addon_name                  = "kube-proxy"
  addon_version               = data.aws_eks_addon_version.this["kube-proxy"].version
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  tags = var.tags
}

resource "aws_eks_addon" "coredns" {
  cluster_name                = var.cluster_name
  addon_name                  = "coredns"
  addon_version               = data.aws_eks_addon_version.this["coredns"].version
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  # CoreDNS precisa de nodes prontos para agendar réplicas — garanta que este
  # módulo receba depends_on dos node groups no root do ambiente.
  configuration_values = jsonencode({
    autoScaling = {
      enabled     = true
      minReplicas = 2
      maxReplicas = 10
    }
  })

  tags = var.tags
}

# ------------------------------------------------------------------------------
# EBS CSI Driver — provisionamento dinâmico de volumes persistentes
# ------------------------------------------------------------------------------
module "ebs_csi_irsa" {
  source = "../irsa"

  role_name                  = "${var.cluster_name}-ebs-csi"
  oidc_provider_arn          = var.oidc_provider_arn
  namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]

  policy_arns = {
    ebs_csi = "${local.managed_policies}/service-role/AmazonEBSCSIDriverPolicy"
  }

  # Permissões KMS adicionais apenas quando uma CMK própria é usada nos volumes.
  policy_json = var.ebs_kms_key_arn == null ? null : jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowGrantsToEc2"
        Effect   = "Allow"
        Action   = ["kms:CreateGrant", "kms:ListGrants", "kms:RevokeGrant"]
        Resource = [var.ebs_kms_key_arn]
        Condition = {
          Bool = { "kms:GrantIsForAWSResource" = "true" }
        }
      },
      {
        Sid    = "AllowKeyUsage"
        Effect = "Allow"
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey",
        ]
        Resource = [var.ebs_kms_key_arn]
      },
    ]
  })

  tags = var.tags
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = var.cluster_name
  addon_name                  = "aws-ebs-csi-driver"
  addon_version               = data.aws_eks_addon_version.this["aws-ebs-csi-driver"].version
  service_account_role_arn    = module.ebs_csi_irsa.role_arn
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  tags = var.tags
}

# ------------------------------------------------------------------------------
# Container Insights (opcional) — métricas e logs para o CloudWatch
# ------------------------------------------------------------------------------
data "aws_eks_addon_version" "cloudwatch" {
  count = var.enable_cloudwatch_observability ? 1 : 0

  addon_name         = "amazon-cloudwatch-observability"
  kubernetes_version = var.cluster_version
  most_recent        = true
}

module "cloudwatch_irsa" {
  count  = var.enable_cloudwatch_observability ? 1 : 0
  source = "../irsa"

  role_name         = "${var.cluster_name}-cloudwatch-agent"
  oidc_provider_arn = var.oidc_provider_arn
  namespace_service_accounts = [
    "amazon-cloudwatch:cloudwatch-agent",
    "amazon-cloudwatch:fluent-bit",
  ]

  policy_arns = {
    cloudwatch_agent = "${local.managed_policies}/CloudWatchAgentServerPolicy"
  }

  tags = var.tags
}

resource "aws_eks_addon" "cloudwatch_observability" {
  count = var.enable_cloudwatch_observability ? 1 : 0

  cluster_name                = var.cluster_name
  addon_name                  = "amazon-cloudwatch-observability"
  addon_version               = data.aws_eks_addon_version.cloudwatch[0].version
  service_account_role_arn    = module.cloudwatch_irsa[0].role_arn
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  tags = var.tags
}
