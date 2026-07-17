variable "name" {
  description = "Nome base da VPC e prefixo dos recursos de rede."
  type        = string
}

variable "cluster_name" {
  description = "Nome do cluster EKS. Usado nas tags de descoberta de subnets pelo AWS Load Balancer Controller."
  type        = string
}

variable "vpc_cidr" {
  description = "Bloco CIDR da VPC. Dimensione com folga: cada pod consome um IP da VPC (VPC CNI)."
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr deve ser um bloco CIDR IPv4 válido, ex.: 10.0.0.0/16."
  }
}

variable "azs" {
  description = "Lista de Availability Zones (mínimo 2, recomendado 3 para produção)."
  type        = list(string)

  validation {
    condition     = length(var.azs) >= 2
    error_message = "Use pelo menos 2 AZs. O control plane do EKS exige subnets em 2+ AZs."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDRs das subnets públicas (ALBs internet-facing e NAT Gateways). Um por AZ."
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_cidrs) == length(var.azs)
    error_message = "public_subnet_cidrs deve ter o mesmo número de elementos que azs."
  }
}

variable "private_subnet_cidrs" {
  description = "CIDRs das subnets privadas (worker nodes e pods). Um por AZ. Dimensione maiores que as públicas."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_cidrs) == length(var.azs)
    error_message = "private_subnet_cidrs deve ter o mesmo número de elementos que azs."
  }
}

variable "single_nat_gateway" {
  description = <<-EOT
    true  = um único NAT Gateway compartilhado (economia de ~USD 65/mês por NAT extra; sem HA — indicado para dev).
    false = um NAT Gateway por AZ (produção: a perda de uma AZ não derruba a saída das demais).
  EOT
  type        = bool
  default     = false
}

variable "enable_flow_logs" {
  description = "Habilita VPC Flow Logs para CloudWatch Logs (auditoria e troubleshooting de rede)."
  type        = bool
  default     = true
}

variable "flow_logs_retention_days" {
  description = "Retenção (dias) do log group de Flow Logs."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags aplicadas a todos os recursos do módulo."
  type        = map(string)
  default     = {}
}
