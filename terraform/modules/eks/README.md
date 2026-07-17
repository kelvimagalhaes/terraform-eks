# Módulo `eks`

Control plane do Amazon EKS com criptografia KMS de Secrets, logs de auditoria,
OIDC provider para IRSA, autenticação por Access Entries e security group
compartilhado dos nodes.

## Uso

```hcl
module "eks" {
  source = "../../modules/eks"

  cluster_name    = "eks-platform-dev"
  cluster_version = "1.34"
  vpc_id          = module.vpc.vpc_id
  subnet_ids      = module.vpc.private_subnet_ids

  public_access_cidrs = ["203.0.113.10/32"] # IP do escritório/VPN

  access_entries = {
    admins = {
      principal_arn = "arn:aws:iam::111122223333:role/PlatformAdmins"
    }
  }

  tags = { Environment = "dev" }
}
```

Detalhes de design em [docs/03-cluster-eks.md](../../../docs/03-cluster-eks.md)
e [docs/04-irsa.md](../../../docs/04-irsa.md).
