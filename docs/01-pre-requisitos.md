# 01 — Pré-requisitos

## Ferramentas

| Ferramenta | Versão mínima | Instalação |
|---|---|---|
| Terraform | 1.11+ | https://developer.hashicorp.com/terraform/install |
| AWS CLI | 2.x | https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html |
| kubectl | dentro de ±1 minor da versão do cluster | https://kubernetes.io/docs/tasks/tools/ |
| helm | 3.x (apenas para inspeção manual; o Terraform instala os charts) | https://helm.sh/docs/intro/install/ |
| make, git | qualquer recente | gerenciador de pacotes do SO |

> Terraform **1.11+** é exigido porque o backend usa locking nativo do S3
> (`use_lockfile = true`), dispensando a tabela DynamoDB.

## Conta e credenciais AWS

1. **Nunca use o root account.** Crie/assuma uma IAM role de administração de
   infraestrutura (via AWS SSO / Identity Center, idealmente).
2. Configure as credenciais:

   ```bash
   aws configure sso   # ou aws configure, para access keys
   aws sts get-caller-identity   # confirme a identidade
   ```

3. Permissões necessárias para o apply: gerenciamento de VPC, EC2, EKS, IAM,
   KMS, CloudWatch Logs e S3 (state). Em empresas, isso normalmente é uma role
   `InfraAdmin` com boundary. Para estudo, `AdministratorAccess` funciona.

> **Quem cria o cluster vira admin dele** (`bootstrap_cluster_creator_admin_permissions = true`).
> Se você aplica com uma role temporária de SSO, adicione uma role permanente do
> time em `access_entries` antes de perder o acesso.

## Backend remoto do state

O state guarda IDs e atributos de toda a infraestrutura — ele **nunca** deve
ficar apenas na sua máquina.

```bash
# 1. Crie o bucket (versionado, criptografado, sem acesso público):
./scripts/bootstrap-backend.sh minha-empresa-terraform-state us-east-1

# 2. Configure o ambiente:
cd terraform/environments/dev
cp backend.hcl.example backend.hcl   # edite com o nome do bucket

# 3. Inicialize:
terraform init -backend-config=backend.hcl
```

## Custos estimados (us-east-1, aproximado)

| Recurso | dev | prod |
|---|---|---|
| Control plane EKS | ~US$ 73/mês | ~US$ 73/mês |
| NAT Gateway | ~US$ 33/mês (1) | ~US$ 100/mês (3) + tráfego |
| Nodes | 2× t3.medium ≈ US$ 60/mês | 3× m6i.large + spot ≈ US$ 300+/mês |
| ALB (por Ingress/grupo) | ~US$ 20/mês | ~US$ 20/mês |
| **Total base** | **~US$ 190/mês** | **~US$ 500+/mês** |

> Para estudo: crie, valide e **destrua no mesmo dia** (`make destroy ENV=dev`).
> Leia antes o procedimento de destruição em [09-validacao-operacao.md](09-validacao-operacao.md).

## CI com OIDC (recomendado para empresas)

O workflow em `.github/workflows/terraform-ci.yml` roda apenas checagens
estáticas (sem credenciais). Para rodar `plan`/`apply` no CI, configure
[GitHub OIDC federado com IAM](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
— nunca access keys estáticas em secrets.

**Próximo passo:** [02 — Rede (VPC)](02-rede.md)
