# ==============================================================================
# Ambiente PROD
#
# Decisões deste ambiente (vs dev):
#   - NAT Gateway por AZ (a perda de uma AZ não afeta a saída das demais).
#   - VPC Flow Logs habilitados (auditoria de rede).
#   - Logs do control plane com retenção de 90 dias.
#   - Dois node groups: "general" (on-demand, workloads estáveis) e "spot"
#     (custo ~70% menor, para workloads stateless tolerantes a interrupção).
#   - Container Insights habilitado (métricas e logs no CloudWatch).
# ==============================================================================

data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  cluster_name = "${var.project}-${var.environment}"
  azs          = slice(data.aws_availability_zones.available.names, 0, 3)

  public_subnet_cidrs  = [for i in range(3) : cidrsubnet(var.vpc_cidr, 8, i)]
  private_subnet_cidrs = [for i in range(3) : cidrsubnet(var.vpc_cidr, 4, i + 1)]

  tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
    Repository  = "aws-eks-platform"
  }
}

module "vpc" {
  source = "../../modules/vpc"

  name                 = local.cluster_name
  cluster_name         = local.cluster_name
  vpc_cidr             = var.vpc_cidr
  azs                  = local.azs
  public_subnet_cidrs  = local.public_subnet_cidrs
  private_subnet_cidrs = local.private_subnet_cidrs

  single_nat_gateway       = false
  enable_flow_logs         = true
  flow_logs_retention_days = 90

  tags = local.tags
}

module "eks" {
  source = "../../modules/eks"

  cluster_name    = local.cluster_name
  cluster_version = var.cluster_version
  vpc_id          = module.vpc.vpc_id
  subnet_ids      = module.vpc.private_subnet_ids

  endpoint_public_access = true
  public_access_cidrs    = var.allowed_public_cidrs

  log_retention_days = 90
  access_entries     = var.access_entries

  tags = local.tags
}

# Workloads estáveis: system add-ons, apps stateful, tudo que não tolera
# interrupção de Spot.
module "node_general" {
  source = "../../modules/node-group"

  cluster_name           = module.eks.cluster_name
  cluster_version        = var.cluster_version
  name                   = "general"
  subnet_ids             = module.vpc.private_subnet_ids
  node_security_group_id = module.eks.node_security_group_id

  instance_types = ["m6i.large"]
  capacity_type  = "ON_DEMAND"
  min_size       = 2
  desired_size   = 3
  max_size       = 6
  disk_size_gb   = 50

  labels = { role = "general" }
  tags   = local.tags
}

# Workloads stateless tolerantes a interrupção. Vários instance types
# similares aumentam a chance de haver capacidade Spot disponível.
module "node_spot" {
  source = "../../modules/node-group"

  cluster_name           = module.eks.cluster_name
  cluster_version        = var.cluster_version
  name                   = "spot"
  subnet_ids             = module.vpc.private_subnet_ids
  node_security_group_id = module.eks.node_security_group_id

  instance_types = ["m6i.large", "m6a.large", "m5.large", "m5a.large"]
  capacity_type  = "SPOT"
  min_size       = 1
  desired_size   = 2
  max_size       = 10
  disk_size_gb   = 50

  labels = { role = "spot", "capacity-type" = "spot" }

  # Para reservar estes nodes só a workloads que declarem toleration:
  # taints = [{ key = "capacity-type", value = "spot", effect = "NO_SCHEDULE" }]

  tags = local.tags
}

module "addons" {
  source = "../../modules/addons"

  cluster_name      = module.eks.cluster_name
  cluster_version   = var.cluster_version
  region            = var.region
  vpc_id            = module.vpc.vpc_id
  oidc_provider_arn = module.eks.oidc_provider_arn

  enable_alb_controller           = true
  enable_metrics_server           = true
  enable_cluster_autoscaler       = true
  enable_cloudwatch_observability = true

  tags = local.tags

  depends_on = [module.node_general, module.node_spot]
}
