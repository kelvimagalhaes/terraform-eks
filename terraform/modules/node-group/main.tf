# ==============================================================================
# EKS Managed Node Group
#
# Usa launch template próprio para garantir controles que o node group
# "puro" não expõe:
#   - IMDSv2 obrigatório (bloqueia SSRF contra o metadata service).
#   - Volume raiz gp3 criptografado.
#   - Security group compartilhado dos nodes (módulo eks) em vez do SG
#     primário do cluster.
#
# Acesso administrativo aos nodes: via SSM Session Manager (política
# AmazonSSMManagedInstanceCore) — sem chaves SSH e sem porta 22 aberta.
# ==============================================================================

data "aws_partition" "current" {}

# ------------------------------------------------------------------------------
# IAM role dos nodes
#
# Nota: a política AmazonEKS_CNI_Policy NÃO é anexada aqui de propósito.
# O VPC CNI usa IRSA (ver módulo addons), seguindo o princípio de menor
# privilégio: pods não herdam permissões de rede da role do node.
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "node_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node" {
  name               = "${var.cluster_name}-${var.name}-node"
  assume_role_policy = data.aws_iam_policy_document.node_assume.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "node_worker" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "node_ecr" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "node_ssm" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ------------------------------------------------------------------------------
# Launch template
# ------------------------------------------------------------------------------
resource "aws_launch_template" "this" {
  name_prefix            = "${var.cluster_name}-${var.name}-"
  update_default_version = true

  vpc_security_group_ids = [var.node_security_group_id]

  metadata_options {
    http_endpoint = "enabled"
    # IMDSv2 obrigatório: exige token de sessão para acessar o metadata service.
    http_tokens = "required"
    # Hop limit 2 permite que o kubelet/agentes em containers acessem o IMDS.
    # Pods de aplicação devem usar IRSA, nunca o IMDS.
    http_put_response_hop_limit = 2
    instance_metadata_tags      = "disabled"
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = var.disk_size_gb
      volume_type           = "gp3"
      encrypted             = true
      kms_key_id            = var.kms_key_arn
      delete_on_termination = true
    }
  }

  monitoring {
    enabled = var.enable_detailed_monitoring
  }

  tag_specifications {
    resource_type = "instance"
    tags          = merge(var.tags, { Name = "${var.cluster_name}-${var.name}" })
  }

  tag_specifications {
    resource_type = "volume"
    tags          = merge(var.tags, { Name = "${var.cluster_name}-${var.name}" })
  }

  tags = var.tags

  lifecycle {
    create_before_destroy = true
  }
}

# ------------------------------------------------------------------------------
# Managed Node Group
# ------------------------------------------------------------------------------
resource "aws_eks_node_group" "this" {
  cluster_name    = var.cluster_name
  node_group_name = var.name
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = var.subnet_ids
  version         = var.cluster_version

  ami_type       = var.ami_type
  capacity_type  = var.capacity_type
  instance_types = var.instance_types

  scaling_config {
    desired_size = var.desired_size
    min_size     = var.min_size
    max_size     = var.max_size
  }

  update_config {
    max_unavailable_percentage = var.max_unavailable_percentage
  }

  launch_template {
    id      = aws_launch_template.this.id
    version = aws_launch_template.this.latest_version
  }

  labels = var.labels

  dynamic "taint" {
    for_each = var.taints

    content {
      key    = taint.value.key
      value  = taint.value.value
      effect = taint.value.effect
    }
  }

  # Managed node groups já aplicam automaticamente as tags de auto-discovery
  # do Cluster Autoscaler (k8s.io/cluster-autoscaler/*) nos Auto Scaling Groups.

  lifecycle {
    # O Cluster Autoscaler altera o desired_size em runtime; sem isso,
    # todo apply tentaria reverter o cluster para o tamanho inicial.
    ignore_changes = [scaling_config[0].desired_size]
  }

  depends_on = [
    aws_iam_role_policy_attachment.node_worker,
    aws_iam_role_policy_attachment.node_ecr,
    aws_iam_role_policy_attachment.node_ssm,
  ]

  tags = var.tags
}
