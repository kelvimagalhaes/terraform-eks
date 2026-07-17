variable "cluster_name" {
  description = "Nome do cluster EKS ao qual o node group pertence."
  type        = string
}

variable "cluster_version" {
  description = "Versão do Kubernetes dos nodes. Mantenha igual à do control plane; o Terraform passa a controlar o momento do upgrade dos nodes."
  type        = string
}

variable "name" {
  description = "Nome do node group (ex.: general, spot, gpu)."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets (privadas) onde os nodes serão lançados."
  type        = list(string)
}

variable "node_security_group_id" {
  description = "SG compartilhado dos nodes (output node_security_group_id do módulo eks)."
  type        = string
}

variable "ami_type" {
  description = "Tipo de AMI. AL2023 é o padrão atual (AL2 foi descontinuada para EKS). Use AL2023_ARM_64_STANDARD para Graviton."
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "instance_types" {
  description = "Tipos de instância. Para SPOT, informe vários tipos similares para aumentar a disponibilidade de capacidade."
  type        = list(string)
  default     = ["m6i.large"]
}

variable "capacity_type" {
  description = "ON_DEMAND ou SPOT."
  type        = string
  default     = "ON_DEMAND"

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.capacity_type)
    error_message = "capacity_type deve ser ON_DEMAND ou SPOT."
  }
}

variable "desired_size" {
  description = "Quantidade inicial de nodes. Após a criação, o Cluster Autoscaler passa a gerenciar (ver lifecycle no main.tf)."
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Mínimo de nodes."
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Máximo de nodes (teto do Cluster Autoscaler)."
  type        = number
  default     = 5
}

variable "disk_size_gb" {
  description = "Tamanho (GiB) do volume raiz gp3 dos nodes."
  type        = number
  default     = 50
}

variable "kms_key_arn" {
  description = "Chave KMS para criptografar os volumes EBS dos nodes. null usa a chave gerenciada aws/ebs."
  type        = string
  default     = null
}

variable "labels" {
  description = "Labels Kubernetes aplicados aos nodes (ex.: { role = \"general\" })."
  type        = map(string)
  default     = {}
}

variable "taints" {
  description = "Taints aplicados aos nodes. effect: NO_SCHEDULE | PREFER_NO_SCHEDULE | NO_EXECUTE."
  type = list(object({
    key    = string
    value  = optional(string)
    effect = string
  }))
  default = []
}

variable "max_unavailable_percentage" {
  description = "Percentual máximo de nodes indisponíveis durante rolling updates do node group."
  type        = number
  default     = 33
}

variable "enable_detailed_monitoring" {
  description = "Habilita CloudWatch detailed monitoring (métricas de 1 min) nas instâncias — tem custo por instância."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags aplicadas a todos os recursos do módulo."
  type        = map(string)
  default     = {}
}
