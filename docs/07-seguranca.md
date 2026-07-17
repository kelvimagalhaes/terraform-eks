# 07 — Segurança

Resumo das decisões de segurança deste repositório e o que adicionar depois.

## O que já está implementado (defesa em profundidade)

### Identidade e acesso

| Controle | Onde |
|---|---|
| IRSA para todo componente que fala com AWS — nenhuma credencial estática no cluster | módulos `irsa`/`addons` |
| Role do node mínima (kubelet, ECR pull, SSM) — sem `AmazonEKS_CNI_Policy` | módulo `node-group` |
| Cluster Autoscaler só escreve em ASGs com a tag do próprio cluster | `addons/helm.tf` |
| Access Entries (modo `API`) com políticas gerenciadas e escopo por namespace | módulo `eks` |
| Trust policies IRSA sempre com condições `sub` + `aud` | módulo `irsa` |

### Criptografia

- **Secrets do etcd**: envelope encryption com CMK dedicada (rotação anual).
- **Volumes dos nodes**: gp3 criptografado (launch template).
- **PVs de aplicação**: StorageClass gp3 com `encrypted: "true"`.
- **State do Terraform**: bucket S3 criptografado e versionado.

### Rede

- Nodes e pods **somente em subnets privadas**; nada tem IP público.
- Security groups com regras mínimas explícitas (ver [03](03-cluster-eks.md)).
- Endpoint público da API restringível por CIDR (`allowed_public_cidrs`) ou
  desligável (`endpoint_public_access = false`).
- VPC Flow Logs em prod.

### Nodes

- **IMDSv2 obrigatório** — mitiga SSRF/roubo de credenciais da role do node.
- **Sem SSH**: acesso via SSM Session Manager (auditado no CloudTrail).
- AMI AL2023 gerenciada pela AWS, atualizada a cada rolling update do MNG.

### Workloads (exemplos do repositório)

- Namespace com **Pod Security Standards `restricted`**.
- Containers `runAsNonRoot`, `readOnlyRootFilesystem`, capabilities dropadas,
  seccomp `RuntimeDefault`.

## Gerenciamento de segredos de aplicação

Secrets nativos são base64, não criptografia — e ficam no etcd (já
criptografado aqui, mas ainda acessíveis a quem tem RBAC). Para segredos de
verdade:

1. **External Secrets Operator (ESO)** — recomendado: sincroniza AWS Secrets
   Manager/SSM Parameter Store → Secrets do Kubernetes. A role IRSA do ESO é
   criada com o módulo `irsa` deste repositório:

   ```hcl
   module "eso_irsa" {
     source                     = "../../modules/irsa"
     role_name                  = "${local.cluster_name}-external-secrets"
     oidc_provider_arn          = module.eks.oidc_provider_arn
     namespace_service_accounts = ["external-secrets:external-secrets"]
     policy_json = jsonencode({
       Version = "2012-10-17"
       Statement = [{
         Effect   = "Allow"
         Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
         Resource = ["arn:aws:secretsmanager:*:*:secret:eks-platform/*"]
       }]
     })
   }
   ```

2. **Secrets Store CSI Driver**: monta o segredo direto no filesystem do pod,
   sem criar Secret no etcd (postura mais rígida, integração mais trabalhosa).

Em ambos: restrinja `Resource` a um prefixo de segredos por
time/aplicação — nunca `*`.

## Hardening adicional (roadmap típico de empresa)

- **NetworkPolicies**: o VPC CNI suporta enforcement nativo
  (`enableNetworkPolicy: "true"` em `configuration_values` do add-on).
  Comece negando tudo entre namespaces e libere o necessário.
- **Imagens**: ECR scan-on-push, imagens mínimas/distroless, tags imutáveis;
  assinatura com Sigstore/ECR signing.
- **Admission policies**: Kyverno ou ValidatingAdmissionPolicy para exigir
  probes/limits, bloquear `:latest`, forçar registries autorizados.
- **Runtime**: GuardDuty EKS Protection (detecção de ameaças em runtime e no
  audit log) — ativação de um clique, alto valor.
- **Postura**: AWS Config + Security Hub (padrão EKS), e `trivy`/`checkov`
  já rodam no CI deste repositório para IaC.

**Próximo passo:** [08 — Deploy de aplicações](08-deploy-aplicacoes.md)
