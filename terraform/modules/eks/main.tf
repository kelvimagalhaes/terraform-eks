# ==============================================================================
# Cluster Amazon EKS — control plane
#
# Implementa:
#   - IAM role do control plane com políticas gerenciadas mínimas.
#   - Criptografia de envelope dos Secrets do etcd com chave KMS dedicada.
#   - Logs do control plane com retenção controlada (log group pré-criado).
#   - OIDC provider para IRSA (IAM Roles for Service Accounts).
#   - Autenticação moderna via EKS Access Entries (sem aws-auth ConfigMap).
#   - Security group compartilhado dos nodes com regras mínimas.
# ==============================================================================

data "aws_partition" "current" {}

# ------------------------------------------------------------------------------
# KMS — criptografia de envelope dos Secrets no etcd
# Sem isso, Secrets ficam apenas com a criptografia de disco padrão do etcd.
# ------------------------------------------------------------------------------
resource "aws_kms_key" "cluster" {
  description             = "Envelope encryption dos Secrets do EKS ${var.cluster_name}"
  enable_key_rotation     = true
  deletion_window_in_days = var.kms_deletion_window_in_days
  tags                    = var.tags
}

resource "aws_kms_alias" "cluster" {
  name          = "alias/eks/${var.cluster_name}"
  target_key_id = aws_kms_key.cluster.key_id
}

# ------------------------------------------------------------------------------
# CloudWatch Log Group do control plane
#
# Pré-criado pelo Terraform (em vez de deixar o EKS criar) para controlar
# retenção e tags. O nome segue o padrão fixo exigido pelo EKS.
# ------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

# ------------------------------------------------------------------------------
# IAM role do control plane
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "cluster_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "cluster" {
  name               = "${var.cluster_name}-cluster"
  assume_role_policy = data.aws_iam_policy_document.cluster_assume.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "cluster_eks" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKSClusterPolicy"
}

# Necessária para Security Groups for Pods e gerenciamento de ENIs pelo cluster.
resource "aws_iam_role_policy_attachment" "cluster_vpc" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKSVPCResourceController"
}

# ------------------------------------------------------------------------------
# Cluster
# ------------------------------------------------------------------------------
resource "aws_eks_cluster" "this" {
  name     = var.cluster_name
  role_arn = aws_iam_role.cluster.arn
  version  = var.cluster_version

  access_config {
    authentication_mode                         = var.authentication_mode
    bootstrap_cluster_creator_admin_permissions = var.bootstrap_cluster_creator_admin_permissions
  }

  vpc_config {
    subnet_ids              = var.subnet_ids
    endpoint_private_access = var.endpoint_private_access
    endpoint_public_access  = var.endpoint_public_access
    public_access_cidrs     = var.endpoint_public_access ? var.public_access_cidrs : null
  }

  encryption_config {
    resources = ["secrets"]

    provider {
      key_arn = aws_kms_key.cluster.arn
    }
  }

  enabled_cluster_log_types = var.enabled_log_types

  upgrade_policy {
    support_type = var.support_type
  }

  # O log group precisa existir antes do cluster para que o EKS o adote
  # (caso contrário o EKS cria um sem retenção configurada).
  depends_on = [
    aws_iam_role_policy_attachment.cluster_eks,
    aws_iam_role_policy_attachment.cluster_vpc,
    aws_cloudwatch_log_group.cluster,
  ]

  tags = var.tags
}

# ------------------------------------------------------------------------------
# OIDC provider — base do IRSA
#
# Registra o issuer OIDC do cluster no IAM. Permite que Service Accounts
# assumam IAM roles via sts:AssumeRoleWithWebIdentity, eliminando credenciais
# estáticas e o uso da role do node pelos pods.
# ------------------------------------------------------------------------------
data "tls_certificate" "oidc" {
  url = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "this" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.oidc.certificates[0].sha1_fingerprint]
  url             = aws_eks_cluster.this.identity[0].oidc[0].issuer
  tags            = var.tags
}

# ------------------------------------------------------------------------------
# Access Entries — RBAC de entrada no cluster via API do EKS
# ------------------------------------------------------------------------------
resource "aws_eks_access_entry" "this" {
  for_each = var.access_entries

  cluster_name      = aws_eks_cluster.this.name
  principal_arn     = each.value.principal_arn
  kubernetes_groups = each.value.kubernetes_groups
  type              = "STANDARD"
  tags              = var.tags
}

resource "aws_eks_access_policy_association" "this" {
  for_each = var.access_entries

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value.principal_arn
  policy_arn    = each.value.policy_arn

  access_scope {
    type       = each.value.access_scope_type
    namespaces = each.value.access_scope_type == "namespace" ? each.value.namespaces : null
  }

  depends_on = [aws_eks_access_entry.this]
}

# ==============================================================================
# Security group compartilhado dos worker nodes
#
# Os managed node groups deste repositório usam este SG (via launch template)
# em vez do SG primário do cluster, dando controle explícito sobre as regras:
#   - node -> node       : todo tráfego (CNI, DNS, comunicação entre pods).
#   - control plane -> node: 443 (webhooks) e 1025-65535 (kubelet 10250,
#     extension API servers como o metrics-server, etc).
#   - node -> control plane: 443 (regra adicionada ao SG do cluster).
# ==============================================================================
resource "aws_security_group" "node" {
  name_prefix = "${var.cluster_name}-node-"
  description = "SG compartilhado dos worker nodes do EKS ${var.cluster_name}"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.cluster_name}-node"
    # Exigida pelo EKS/CNI para identificar SGs pertencentes ao cluster.
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
  })

  lifecycle {
    create_before_destroy = true
  }
}

locals {
  # SG primário criado pelo EKS, anexado às ENIs do control plane.
  cluster_primary_sg = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

resource "aws_vpc_security_group_ingress_rule" "node_self_all" {
  security_group_id            = aws_security_group.node.id
  description                  = "Node-to-node: todo trafego (pods, CNI, DNS)"
  ip_protocol                  = "-1"
  referenced_security_group_id = aws_security_group.node.id
}

resource "aws_vpc_security_group_ingress_rule" "node_from_cluster_https" {
  security_group_id            = aws_security_group.node.id
  description                  = "Control plane -> node: webhooks em 443"
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  referenced_security_group_id = local.cluster_primary_sg
}

resource "aws_vpc_security_group_ingress_rule" "node_from_cluster_ephemeral" {
  security_group_id            = aws_security_group.node.id
  description                  = "Control plane -> node: kubelet (10250) e extension API servers"
  ip_protocol                  = "tcp"
  from_port                    = 1025
  to_port                      = 65535
  referenced_security_group_id = local.cluster_primary_sg
}

resource "aws_vpc_security_group_egress_rule" "node_all" {
  security_group_id = aws_security_group.node.id
  description       = "Saida liberada (imagens, APIs AWS via NAT/endpoints)"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# Nodes -> API server (endpoint privado usa o SG do cluster).
resource "aws_vpc_security_group_ingress_rule" "cluster_from_nodes" {
  security_group_id            = local.cluster_primary_sg
  description                  = "Nodes -> API server em 443"
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  referenced_security_group_id = aws_security_group.node.id
}
