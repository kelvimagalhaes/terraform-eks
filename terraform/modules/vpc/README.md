# Módulo `vpc`

Rede de referência para Amazon EKS: subnets públicas (NAT + load balancers
internet-facing) e privadas (nodes/pods) distribuídas em múltiplas AZs, com as
tags de descoberta exigidas pelo AWS Load Balancer Controller, endpoint S3 e
Flow Logs opcionais.

## Uso

```hcl
module "vpc" {
  source = "../../modules/vpc"

  name                 = "eks-platform-dev"
  cluster_name         = "eks-platform-dev"
  vpc_cidr             = "10.0.0.0/16"
  azs                  = ["us-east-1a", "us-east-1b", "us-east-1c"]
  public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24"]
  private_subnet_cidrs = ["10.0.16.0/20", "10.0.32.0/20", "10.0.48.0/20"]
  single_nat_gateway   = true # false em produção

  tags = { Environment = "dev" }
}
```

Detalhes de design em [docs/02-rede.md](../../../docs/02-rede.md).
