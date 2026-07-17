variable "cluster_name" {
  description = "Nome do cluster EKS."
  type        = string
}

variable "cluster_version" {
  description = "Versão do Kubernetes do cluster — usada para resolver versões compatíveis dos add-ons."
  type        = string
}

variable "region" {
  description = "Região AWS (passada aos charts que precisam chamar APIs regionais)."
  type        = string
}

variable "vpc_id" {
  description = "ID da VPC do cluster (exigido pelo AWS Load Balancer Controller)."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN do OIDC provider do cluster, para criação das roles IRSA."
  type        = string
}

variable "ebs_kms_key_arn" {
  description = "Chave KMS usada pelo EBS CSI Driver para volumes criptografados. null usa a chave gerenciada aws/ebs (nenhuma permissão KMS extra é necessária)."
  type        = string
  default     = null
}

# ------------------------------------------------------------------------------
# Feature flags
# ------------------------------------------------------------------------------
variable "enable_alb_controller" {
  description = "Instala o AWS Load Balancer Controller (Ingress -> ALB, Service -> NLB)."
  type        = bool
  default     = true
}

variable "enable_metrics_server" {
  description = "Instala o Metrics Server (kubectl top, HPA)."
  type        = bool
  default     = true
}

variable "enable_cluster_autoscaler" {
  description = "Instala o Cluster Autoscaler (escala os node groups). Avalie Karpenter como alternativa moderna — ver docs/05-addons.md."
  type        = bool
  default     = true
}

variable "enable_cloudwatch_observability" {
  description = "Instala o add-on amazon-cloudwatch-observability (Container Insights: métricas + logs de aplicação)."
  type        = bool
  default     = false
}

# ------------------------------------------------------------------------------
# Versões dos charts Helm — sempre fixadas (pinned) para deploys reproduzíveis.
# Atualize deliberadamente, lendo os changelogs.
# ------------------------------------------------------------------------------
variable "alb_controller_chart_version" {
  description = "Versão do chart eks/aws-load-balancer-controller."
  type        = string
  default     = "3.4.2"
}

variable "metrics_server_chart_version" {
  description = "Versão do chart metrics-server/metrics-server."
  type        = string
  default     = "3.13.1"
}

variable "cluster_autoscaler_chart_version" {
  description = "Versão do chart autoscaler/cluster-autoscaler."
  type        = string
  default     = "9.58.0"
}

variable "cluster_autoscaler_image_tag" {
  description = "Tag da imagem do Cluster Autoscaler. null deriva da versão do cluster (v<major.minor>.0) — a versão do CA deve acompanhar a minor do Kubernetes."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags aplicadas aos recursos AWS do módulo."
  type        = map(string)
  default     = {}
}
