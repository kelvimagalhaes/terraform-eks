# Módulo `addons`

Camada de plataforma do cluster:

| Componente | Mecanismo | IRSA | Função |
|---|---|---|---|
| vpc-cni | EKS managed add-on | ✅ `AmazonEKS_CNI_Policy` | Rede dos pods (IPs da VPC) |
| kube-proxy | EKS managed add-on | — | Regras de Service |
| coredns | EKS managed add-on (com autoscaling) | — | DNS do cluster |
| aws-ebs-csi-driver | EKS managed add-on | ✅ `AmazonEBSCSIDriverPolicy` (+ KMS opcional) | Volumes persistentes |
| aws-load-balancer-controller | Helm (pinned) | ✅ política oficial em `policies/` | Ingress → ALB, Service → NLB |
| metrics-server | Helm (pinned) | — | `kubectl top` / HPA |
| cluster-autoscaler | Helm (pinned) | ✅ política custom restrita por tag | Escala node groups |
| amazon-cloudwatch-observability | EKS managed add-on (opcional) | ✅ `CloudWatchAgentServerPolicy` | Container Insights |

## Pré-requisitos de uso

- O provider `helm` deve estar configurado no root do ambiente apontando para
  o cluster (ver `terraform/environments/*/providers.tf`).
- Chame este módulo com `depends_on` nos node groups: CoreDNS e os charts
  precisam de nodes prontos para agendar pods.

## Atualização de versões

As versões dos charts são fixadas em `variables.tf`. Ao atualizar o
`aws-load-balancer-controller`, baixe também a política IAM correspondente:

```bash
curl -o policies/aws-load-balancer-controller.json \
  https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v<versão>/docs/install/iam_policy.json
```

Detalhes em [docs/05-addons.md](../../../docs/05-addons.md).
