# 02 — Rede (VPC)

Código: [`terraform/modules/vpc`](../terraform/modules/vpc/)

## Topologia

```
                        ┌────────────────────────────────────────────┐
                        │                 VPC 10.0.0.0/16            │
   Internet ◄──── IGW ──┤                                            │
                        │  AZ-a            AZ-b            AZ-c      │
                        │  ┌───────────┐  ┌───────────┐  ┌─────────┐ │
              públicas  │  │10.0.0.0/24│  │10.0.1.0/24│  │10.0.2../│ │
                        │  │ NAT | ALB │  │ (NAT) ALB │  │ (NAT)   │ │
                        │  └─────┬─────┘  └───────────┘  └─────────┘ │
                        │        ▼                                   │
                        │  ┌────────────┐ ┌────────────┐ ┌─────────┐ │
              privadas  │  │10.0.16.0/20│ │10.0.32.0/20│ │10.0.48./│ │
                        │  │ nodes+pods │ │ nodes+pods │ │ ...     │ │
                        │  └────────────┘ └────────────┘ └─────────┘ │
                        └────────────────────────────────────────────┘
```

## Decisões de design

### Dimensionamento dos CIDRs

O **VPC CNI atribui a cada pod um IP real da subnet**. Um node m6i.large
suporta ~29 pods = 30 IPs consumidos por node. Por isso:

- Subnets **privadas /20** (4.091 IPs úteis cada): nodes e pods.
- Subnets **públicas /24**: apenas NAT e ENIs de ALB — pouquíssimos IPs.

Ficar sem IPs na subnet é uma das falhas mais comuns (e dolorosas) em EKS:
pods travam em `ContainerCreating`. Dimensione com folga desde o dia 1 —
mudar CIDR depois exige recriar subnets.

### Tags de descoberta de subnets

O AWS Load Balancer Controller descobre automaticamente onde criar LBs:

| Tag | Subnet | Efeito |
|---|---|---|
| `kubernetes.io/role/elb = 1` | públicas | ALB/NLB internet-facing |
| `kubernetes.io/role/internal-elb = 1` | privadas | ALB/NLB internos |
| `kubernetes.io/cluster/<nome> = shared` | ambas | associação ao cluster |

Sem essas tags, todo Ingress falha com erro de descoberta de subnet.

### Estratégia de NAT

| | `single_nat_gateway = true` (dev) | `false` (prod) |
|---|---|---|
| Custo | 1× ~US$ 33/mês | 3× ~US$ 100/mês |
| Resiliência | perda da AZ do NAT derruba toda a saída | falha isolada por AZ |
| Tráfego cross-AZ | sim (custo por GB) | não |

### VPC Endpoint S3 (Gateway)

Gratuito e sem manutenção. Pulls do ECR baixam as camadas de imagem do S3;
com o endpoint, esse tráfego não passa pelo NAT (economia direta no custo
por GB processado). Para clusters sem saída à internet, adicione também
endpoints de interface (`ecr.api`, `ecr.dkr`, `sts`, `ec2`, `logs`).

### Flow Logs

Habilitados em prod (`enable_flow_logs = true`): registram aceites/rejeições
de tráfego por ENI — essenciais para auditoria e troubleshooting de security
group. Retenção controlada por `flow_logs_retention_days`.

### Uma route table por subnet privada

Permite NAT independente por AZ hoje e rotas específicas por AZ amanhã
(Transit Gateway, peering, inspeção centralizada) sem refatorar.

**Próximo passo:** [03 — Cluster EKS e Node Groups](03-cluster-eks.md)
