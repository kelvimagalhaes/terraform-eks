variable "region" {
  description = "Região AWS do ambiente."
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Nome do projeto — prefixo de todos os recursos."
  type        = string
  default     = "eks-platform"
}

variable "environment" {
  description = "Nome do ambiente."
  type        = string
  default     = "dev"
}

variable "cluster_version" {
  description = "Versão do Kubernetes do cluster."
  type        = string
  default     = "1.34"
}

variable "vpc_cidr" {
  description = "CIDR da VPC. Não sobreponha com outras VPCs/on-premises que precisem de peering."
  type        = string
  default     = "10.0.0.0/16"
}

variable "allowed_public_cidrs" {
  description = "CIDRs autorizados a acessar o endpoint público da API do cluster. Restrinja ao IP do escritório/VPN."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "access_entries" {
  description = "Access entries adicionais do cluster (roles/users IAM do time). Ver módulo eks."
  type = map(object({
    principal_arn     = string
    kubernetes_groups = optional(list(string), [])
    policy_arn        = optional(string, "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy")
    access_scope_type = optional(string, "cluster")
    namespaces        = optional(list(string), [])
  }))
  default = {}
}
