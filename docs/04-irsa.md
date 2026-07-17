# 04 — IRSA: IAM Roles for Service Accounts

Código: [`terraform/modules/irsa`](../terraform/modules/irsa/)

## O problema que o IRSA resolve

Sem IRSA, um pod que precisa chamar APIs da AWS tem duas opções ruins:

1. **Herdar a role do node** (via IMDS): *todos* os pods do node ganham as
   mesmas permissões — o oposto de menor privilégio.
2. **Access keys em Secret**: credenciais estáticas, rotação manual, risco de
   vazamento.

IRSA dá a **cada workload sua própria IAM role**, com credenciais temporárias
emitidas pelo STS, sem nenhum segredo armazenado.

## Como funciona

```
┌──────────────────────────── EKS ────────────────────────────┐
│  1. ServiceAccount anotada com eks.amazonaws.com/role-arn   │
│  2. Kubelet projeta token OIDC no pod                       │
│  3. Webhook injeta AWS_ROLE_ARN + AWS_WEB_IDENTITY_TOKEN_FILE│
└──────────────────────────────┬──────────────────────────────┘
                               │ 4. SDK chama sts:AssumeRoleWithWebIdentity
                               ▼
┌──────────────────────────── IAM ────────────────────────────┐
│  5. Valida o token contra o OIDC provider do cluster        │
│  6. Confere a trust policy:                                 │
│       sub == system:serviceaccount:<ns>:<sa>   ✅           │
│       aud == sts.amazonaws.com                 ✅           │
│  7. Emite credenciais temporárias da role                   │
└─────────────────────────────────────────────────────────────┘
```

## Anatomia da trust policy (o coração da segurança)

```json
{
  "Effect": "Allow",
  "Principal": { "Federated": "arn:aws:iam::...:oidc-provider/oidc.eks..." },
  "Action": "sts:AssumeRoleWithWebIdentity",
  "Condition": {
    "StringEquals": {
      "oidc.eks...:sub": "system:serviceaccount:minha-app:s3-reader",
      "oidc.eks...:aud": "sts.amazonaws.com"
    }
  }
}
```

- A condição **`sub`** restringe a role àquela service account específica.
  Sem ela, *qualquer pod do cluster* poderia assumir a role.
- A condição **`aud`** impede reuso de tokens emitidos para outros fins.
- O módulo `irsa` gera as duas sempre — impossível esquecer.

## Quem usa IRSA neste repositório

| Componente | Service Account | Política |
|---|---|---|
| VPC CNI | `kube-system:aws-node` | `AmazonEKS_CNI_Policy` |
| EBS CSI Driver | `kube-system:ebs-csi-controller-sa` | `AmazonEBSCSIDriverPolicy` |
| ALB Controller | `kube-system:aws-load-balancer-controller` | política oficial do projeto |
| Cluster Autoscaler | `kube-system:cluster-autoscaler` | custom, escrita restrita por tag |
| CloudWatch agent | `amazon-cloudwatch:cloudwatch-agent` | `CloudWatchAgentServerPolicy` |

Note o padrão: **a role do node carrega o mínimo** (kubelet, ECR pull, SSM) e
cada componente carrega exatamente o que precisa.

## Criando uma role para sua aplicação

Ver exemplo completo e testável em
[`kubernetes/irsa-demo/README.md`](../kubernetes/irsa-demo/README.md).

## IRSA vs EKS Pod Identity

O **Pod Identity** (mais novo) simplifica o setup (sem OIDC provider por
cluster, associação via API do EKS). IRSA continua sendo o mecanismo com
suporte mais amplo (todos os add-ons e charts o suportam; Pod Identity ainda
tem lacunas) e é o que este repositório usa. Os conceitos são equivalentes —
migrar depois é trocar a associação, não a arquitetura.

**Próximo passo:** [05 — Add-ons](05-addons.md)
