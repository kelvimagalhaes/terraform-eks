# ==============================================================================
# Componentes de plataforma instalados via Helm
#
# Todos os charts têm versão fixada (pinned) e IRSA com política de menor
# privilégio criada por este módulo.
# ==============================================================================

# ------------------------------------------------------------------------------
# AWS Load Balancer Controller
#
# Observa Ingress/Service e provisiona ALBs/NLBs. A política IAM é a oficial
# do projeto (docs/install/iam_policy.json), versionada neste repositório em
# policies/ — atualize-a junto com o chart.
# ------------------------------------------------------------------------------
module "alb_controller_irsa" {
  count  = var.enable_alb_controller ? 1 : 0
  source = "../irsa"

  role_name                  = "${var.cluster_name}-alb-controller"
  oidc_provider_arn          = var.oidc_provider_arn
  namespace_service_accounts = ["kube-system:aws-load-balancer-controller"]
  policy_json                = file("${path.module}/policies/aws-load-balancer-controller.json")

  tags = var.tags
}

resource "helm_release" "alb_controller" {
  count = var.enable_alb_controller ? 1 : 0

  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.alb_controller_chart_version
  namespace  = "kube-system"

  set {
    name  = "clusterName"
    value = var.cluster_name
  }

  set {
    name  = "region"
    value = var.region
  }

  set {
    name  = "vpcId"
    value = var.vpc_id
  }

  set {
    name  = "serviceAccount.create"
    value = "true"
  }

  set {
    name  = "serviceAccount.name"
    value = "aws-load-balancer-controller"
  }

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = module.alb_controller_irsa[0].role_arn
  }

  # HA: duas réplicas com leader election (padrão do chart).
  set {
    name  = "replicaCount"
    value = "2"
  }
}

# ------------------------------------------------------------------------------
# Metrics Server — alimenta `kubectl top` e o Horizontal Pod Autoscaler
# ------------------------------------------------------------------------------
resource "helm_release" "metrics_server" {
  count = var.enable_metrics_server ? 1 : 0

  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = var.metrics_server_chart_version
  namespace  = "kube-system"

  values = [yamlencode({
    replicas = 2

    podDisruptionBudget = {
      enabled      = true
      minAvailable = 1
    }

    resources = {
      requests = { cpu = "100m", memory = "200Mi" }
      limits   = { memory = "400Mi" }
    }
  })]
}

# ------------------------------------------------------------------------------
# Cluster Autoscaler
#
# Descobre os ASGs dos managed node groups pelas tags
# k8s.io/cluster-autoscaler/{enabled,<cluster>} (aplicadas automaticamente
# pelo EKS) e ajusta o desired capacity conforme pods pendentes.
#
# Menor privilégio: ações de escrita são restritas a ASGs com a tag do
# próprio cluster — o autoscaler não consegue alterar ASGs de outros clusters.
# ------------------------------------------------------------------------------
locals {
  cluster_autoscaler_image_tag = coalesce(
    var.cluster_autoscaler_image_tag,
    "v${var.cluster_version}.0"
  )
}

module "cluster_autoscaler_irsa" {
  count  = var.enable_cluster_autoscaler ? 1 : 0
  source = "../irsa"

  role_name                  = "${var.cluster_name}-cluster-autoscaler"
  oidc_provider_arn          = var.oidc_provider_arn
  namespace_service_accounts = ["kube-system:cluster-autoscaler"]

  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DescribeOnly"
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:DescribeTags",
          "ec2:DescribeImages",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeLaunchTemplateVersions",
          "ec2:GetInstanceTypesFromInstanceRequirements",
          "eks:DescribeNodegroup",
        ]
        Resource = "*"
      },
      {
        Sid    = "ScaleOwnedAsgsOnly"
        Effect = "Allow"
        Action = [
          "autoscaling:SetDesiredCapacity",
          "autoscaling:TerminateInstanceInAutoScalingGroup",
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/k8s.io/cluster-autoscaler/${var.cluster_name}" = "owned"
          }
        }
      },
    ]
  })

  tags = var.tags
}

resource "helm_release" "cluster_autoscaler" {
  count = var.enable_cluster_autoscaler ? 1 : 0

  name       = "cluster-autoscaler"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = var.cluster_autoscaler_chart_version
  namespace  = "kube-system"

  set {
    name  = "autoDiscovery.clusterName"
    value = var.cluster_name
  }

  set {
    name  = "awsRegion"
    value = var.region
  }

  # A versão do CA deve acompanhar a minor do Kubernetes do cluster.
  set {
    name  = "image.tag"
    value = local.cluster_autoscaler_image_tag
  }

  set {
    name  = "rbac.serviceAccount.create"
    value = "true"
  }

  set {
    name  = "rbac.serviceAccount.name"
    value = "cluster-autoscaler"
  }

  set {
    name  = "rbac.serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = module.cluster_autoscaler_irsa[0].role_arn
  }

  # Trata node groups com mesmos labels/instância como um só pool ao decidir onde escalar.
  set {
    name  = "extraArgs.balance-similar-node-groups"
    value = "true"
  }

  # Permite drenar nodes mesmo com pods de sistema (kube-system) neles.
  set {
    name  = "extraArgs.skip-nodes-with-system-pods"
    value = "false"
  }

  # Escolhe o node group que desperdiça menos recursos ao escalar.
  set {
    name  = "extraArgs.expander"
    value = "least-waste"
  }
}
