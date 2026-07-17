# Módulo `node-group`

EKS Managed Node Group com launch template endurecido: IMDSv2 obrigatório,
volume gp3 criptografado, acesso administrativo via SSM (sem SSH) e SG
compartilhado dos nodes.

## Uso

```hcl
module "node_general" {
  source = "../../modules/node-group"

  cluster_name           = module.eks.cluster_name
  cluster_version        = "1.34"
  name                   = "general"
  subnet_ids             = module.vpc.private_subnet_ids
  node_security_group_id = module.eks.node_security_group_id

  instance_types = ["m6i.large"]
  min_size       = 2
  desired_size   = 3
  max_size       = 6

  labels = { role = "general" }
  tags   = { Environment = "prod" }
}
```

Para um pool Spot, use `capacity_type = "SPOT"` com múltiplos
`instance_types` similares. Detalhes em
[docs/03-cluster-eks.md](../../../docs/03-cluster-eks.md).
