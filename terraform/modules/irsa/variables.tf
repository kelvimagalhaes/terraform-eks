variable "role_name" {
  description = "Nome da IAM role a ser criada."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN do OIDC provider do cluster (output oidc_provider_arn do módulo eks)."
  type        = string
}

variable "namespace_service_accounts" {
  description = "Service accounts autorizadas a assumir a role, no formato \"namespace:service-account\". Ex.: [\"kube-system:aws-load-balancer-controller\"]."
  type        = list(string)

  validation {
    condition     = alltrue([for sa in var.namespace_service_accounts : can(regex("^[^:]+:[^:]+$", sa))])
    error_message = "Cada item deve seguir o formato \"namespace:service-account\"."
  }
}

variable "policy_arns" {
  description = "Mapa de políticas gerenciadas a anexar à role. Ex.: { ebs_csi = \"arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy\" }."
  type        = map(string)
  default     = {}
}

variable "policy_json" {
  description = "Política inline (JSON) a anexar à role. Use para políticas customizadas de menor privilégio."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags aplicadas à role."
  type        = map(string)
  default     = {}
}
