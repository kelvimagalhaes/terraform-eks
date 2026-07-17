# Módulo `irsa`

Fábrica de IAM Roles for Service Accounts: cria uma role com trust policy OIDC
restrita a service accounts específicas (`namespace:service-account`), com
políticas gerenciadas e/ou inline.

## Uso

```hcl
module "app_s3_reader" {
  source = "../../modules/irsa"

  role_name                  = "meu-cluster-app-s3-reader"
  oidc_provider_arn          = module.eks.oidc_provider_arn
  namespace_service_accounts = ["minha-app:s3-reader"]

  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:ListBucket"]
      Resource = ["arn:aws:s3:::meu-bucket", "arn:aws:s3:::meu-bucket/*"]
    }]
  })
}
```

No Kubernetes, anote a service account:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: s3-reader
  namespace: minha-app
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::111122223333:role/meu-cluster-app-s3-reader
```

Explicação completa do mecanismo em [docs/04-irsa.md](../../../docs/04-irsa.md).
