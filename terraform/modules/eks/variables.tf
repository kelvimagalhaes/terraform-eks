variable "cluster_name" {
  description = "Nome do cluster EKS."
  type        = string

  validation {
    condition     = can(regex("^[0-9A-Za-z][A-Za-z0-9-_]{0,99}$", var.cluster_name))
    error_message = "Nome do cluster deve ter até 100 caracteres alfanuméricos, hífens ou underscores."
  }
}

variable "cluster_version" {
  description = "Versão do Kubernetes (ex.: \"1.34\"). Consulte o calendário de suporte do EKS antes de escolher."
  type        = string
}

variable "vpc_id" {
  description = "ID da VPC onde o cluster será criado."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets (privadas) para as ENIs do control plane e comunicação com os nodes."
  type        = list(string)
}

variable "endpoint_public_access" {
  description = "Expõe o endpoint da API do cluster publicamente. Em produção, restrinja com public_access_cidrs ou desabilite e acesse via VPN/DirectConnect."
  type        = bool
  default     = true
}

variable "endpoint_private_access" {
  description = "Habilita o endpoint privado da API (acesso a partir da VPC). Mantenha true: nodes e ferramentas internas usam este caminho."
  type        = bool
  default     = true
}

variable "public_access_cidrs" {
  description = "CIDRs com permissão de acesso ao endpoint público da API. Restrinja ao IP do escritório/VPN."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "authentication_mode" {
  description = "Modo de autenticação do cluster. 'API' usa exclusivamente Access Entries (recomendado); 'API_AND_CONFIG_MAP' mantém compatibilidade com o aws-auth ConfigMap legado."
  type        = string
  default     = "API"

  validation {
    condition     = contains(["API", "API_AND_CONFIG_MAP"], var.authentication_mode)
    error_message = "authentication_mode deve ser 'API' ou 'API_AND_CONFIG_MAP'."
  }
}

variable "bootstrap_cluster_creator_admin_permissions" {
  description = "Concede admin ao principal que cria o cluster (útil no bootstrap; gerencie admins definitivos via access_entries)."
  type        = bool
  default     = true
}

variable "access_entries" {
  description = <<-EOT
    Mapa de Access Entries: concede acesso ao cluster para roles/users IAM sem editar ConfigMap.
    Exemplo:
      admins = {
        principal_arn = "arn:aws:iam::111122223333:role/PlatformAdmins"
        policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
      }
      devs = {
        principal_arn     = "arn:aws:iam::111122223333:role/Developers"
        policy_arn        = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
        access_scope_type = "namespace"
        namespaces        = ["app-*"]
      }
  EOT
  type = map(object({
    principal_arn     = string
    kubernetes_groups = optional(list(string), [])
    policy_arn        = optional(string, "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy")
    access_scope_type = optional(string, "cluster")
    namespaces        = optional(list(string), [])
  }))
  default = {}
}

variable "enabled_log_types" {
  description = "Tipos de log do control plane enviados ao CloudWatch Logs."
  type        = list(string)
  default     = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
}

variable "log_retention_days" {
  description = "Retenção (dias) dos logs do control plane. Auditoria/compliance normalmente exige 90+."
  type        = number
  default     = 90
}

variable "support_type" {
  description = "'STANDARD' força upgrades dentro da janela normal de suporte; 'EXTENDED' permite suporte estendido (custo adicional por hora de cluster)."
  type        = string
  default     = "STANDARD"

  validation {
    condition     = contains(["STANDARD", "EXTENDED"], var.support_type)
    error_message = "support_type deve ser 'STANDARD' ou 'EXTENDED'."
  }
}

variable "kms_deletion_window_in_days" {
  description = "Janela de espera para exclusão da chave KMS de secrets."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags aplicadas a todos os recursos do módulo."
  type        = map(string)
  default     = {}
}
