# irsa-demo — validando IAM Roles for Service Accounts

Prova fim a fim que pods assumem IAM roles **sem credenciais estáticas**.

## 1. Crie a role (Terraform)

Adicione ao root do ambiente (ex.: `terraform/environments/dev/main.tf`):

```hcl
module "irsa_demo" {
  source = "../../modules/irsa"

  role_name                  = "${local.cluster_name}-irsa-demo"
  oidc_provider_arn          = module.eks.oidc_provider_arn
  namespace_service_accounts = ["irsa-demo:irsa-demo"]

  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:ListAllMyBuckets"]
      Resource = "*"
    }]
  })

  tags = local.tags
}

output "irsa_demo_role_arn" {
  value = module.irsa_demo.role_arn
}
```

## 2. Aplique os manifestos

```bash
terraform apply
ROLE_ARN=$(terraform output -raw irsa_demo_role_arn)
sed "s|ROLE_ARN|$ROLE_ARN|" kubernetes/irsa-demo/manifests.yaml | kubectl apply -f -
```

## 3. Verifique

```bash
kubectl -n irsa-demo wait --for=condition=complete job/irsa-demo --timeout=120s
kubectl -n irsa-demo logs job/irsa-demo
```

O `sts get-caller-identity` deve mostrar a role `*-irsa-demo` — não a role do
node. É isso que garante o menor privilégio por workload.

## Como funciona por baixo

1. O kubelet monta na SA um token OIDC projetado (`/var/run/secrets/eks.amazonaws.com/serviceaccount/token`).
2. O webhook do EKS injeta as env vars `AWS_ROLE_ARN` e `AWS_WEB_IDENTITY_TOKEN_FILE` no pod.
3. Os SDKs da AWS fazem `sts:AssumeRoleWithWebIdentity` automaticamente.
4. A trust policy da role só aceita tokens da SA `irsa-demo:irsa-demo` deste cluster.

Detalhes em [docs/04-irsa.md](../../docs/04-irsa.md).
