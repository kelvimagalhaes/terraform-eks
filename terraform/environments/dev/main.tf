# ==============================================================================
# Ambiente DEV
#
# Decisões deste ambiente (vs prod):
#   - NAT Gateway único (economia; sem HA de saída).
#   - Flow logs desabilitados.
#   - Node group único com instâncias burstable (t3).
#   - Container Insights desabilitado (use `kubectl top` / metrics-server).
# ==============================================================================

data "aws_availability_zones" "available" {
  state = "available"

  # Exclui Local Zones/Wavelength — EKS exige AZs padrão.
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  cluster_name = "${var.project}-${var.environment}"
  azs          = slice(data.aws_availability_zones.available.names, 0, 3)

  # /24 públicas (poucos IPs: NAT + ALBs) e /20 privadas (nodes + pods:
  # o VPC CNI atribui um IP da subnet a cada pod — dimensione com folga).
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

  single_nat_gateway = true
  enable_flow_logs   = false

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

  log_retention_days = 30
  access_entries     = var.access_entries

  tags = local.tags
}

module "node_general" {
  source = "../../modules/node-group"

  cluster_name           = module.eks.cluster_name
  cluster_version        = var.cluster_version
  name                   = "general"
  subnet_ids             = module.vpc.private_subnet_ids
  node_security_group_id = module.eks.node_security_group_id

  instance_types = ["t3.medium"]
  capacity_type  = "ON_DEMAND"
  min_size       = 1
  desired_size   = 2
  max_size       = 5
  disk_size_gb   = 30

  labels = { role = "general" }
  tags   = local.tags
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
  enable_cloudwatch_observability = false

  tags = local.tags

  # CoreDNS e os charts Helm precisam de nodes prontos para agendar pods.
  depends_on = [module.node_general]
}
