# AWS EKS Platform

Implementação de referência, pronta para produção, de um cluster **Amazon EKS**
completo com **Terraform** — rede, cluster, node groups, IRSA, ALB Controller,
storage persistente, autoscaling, observabilidade e segurança, com documentação
detalhada de cada decisão.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.11-844FBA?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-EKS%201.34-FF9900?logo=amazonwebservices&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-1.34-326CE5?logo=kubernetes&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green)

## Arquitetura

```mermaid
flowchart TB
    subgraph internet[Internet]
        user((Usuários))
    end

    subgraph vpc["VPC (3 AZs)"]
        subgraph public["Subnets públicas"]
            alb["ALB<br/>(criado pelo LB Controller)"]
            nat["NAT Gateway(s)"]
        end

        subgraph private["Subnets privadas"]
            subgraph cluster["Cluster EKS"]
                direction TB
                ng1["Node group general<br/>(on-demand)"]
                ng2["Node group spot<br/>(prod)"]
                addons["Add-ons: VPC CNI · CoreDNS · kube-proxy<br/>EBS CSI · LB Controller · Metrics Server<br/>Cluster Autoscaler"]
            end
        end
    end

    subgraph aws[Serviços AWS]
        ecr[ECR]
        kms[KMS<br/>Secrets/EBS]
        cw["CloudWatch<br/>logs + Container Insights"]
        iam["IAM<br/>OIDC / IRSA"]
        ebs[(EBS gp3)]
    end

    user -->|HTTPS| alb -->|target-type: ip| ng1 & ng2
    ng1 & ng2 -->|egress| nat --> internet
    cluster --- iam
    cluster --- kms
    cluster --- cw
    ng1 & ng2 --- ecr
    addons --- ebs
```

## O que está implementado

| Área | Destaques |
|---|---|
| **Rede** | VPC 3 AZs, subnets públicas/privadas com tags de descoberta de LB, NAT único (dev) ou por AZ (prod), endpoint S3, Flow Logs |
| **Cluster** | KMS envelope encryption de Secrets, logs do control plane com retenção, endpoint restringível, Access Entries (modo `API`) |
| **Nodes** | Managed Node Groups AL2023, IMDSv2 obrigatório, gp3 criptografado, SSM (sem SSH), on-demand + Spot, taints/labels |
| **IRSA** | OIDC provider + módulo reutilizável; todos os componentes com role própria de menor privilégio |
| **Ingress** | AWS Load Balancer Controller (chart pinned, política IAM oficial versionada), exemplos com ALB, TLS/ACM, ALB compartilhado |
| **Storage** | EBS CSI Driver (managed add-on + IRSA), StorageClass gp3 criptografada, exemplo com StatefulSet |
| **Autoscaling** | Metrics Server → HPA (pods) + Cluster Autoscaler (nodes) com política restrita por tag |
| **Observabilidade** | Logs do control plane, Container Insights (prod), caminho Prometheus/Grafana documentado |
| **Segurança** | Menor privilégio em todas as roles, criptografia em repouso, subnets privadas, PSS `restricted`, segredos via ESO (documentado) |
| **Qualidade** | fmt/validate/tflint/trivy no CI, pre-commit hooks, versões pinadas, Makefile |

## Estrutura do repositório

```
├── terraform/
│   ├── modules/
│   │   ├── vpc/          # rede: subnets, NAT, endpoints, flow logs
│   │   ├── eks/          # control plane, KMS, OIDC, access entries, SGs
│   │   ├── node-group/   # MNG + launch template endurecido
│   │   ├── irsa/         # fábrica de roles para service accounts
│   │   └── addons/       # managed add-ons + charts Helm (pinned)
│   └── environments/
│       ├── dev/          # 1 NAT, t3.medium, custo mínimo
│       └── prod/         # NAT/AZ, on-demand + spot, Container Insights
├── kubernetes/
│   ├── game-2048/        # smoke test do ALB
│   ├── sample-app/       # deploy padrão de produção (probes, HPA, PDB...)
│   ├── storage/          # StorageClass gp3 + StatefulSet
│   └── irsa-demo/        # prova do IRSA fim a fim
├── docs/                 # guia passo a passo (01 a 09)
├── scripts/              # bootstrap do backend, validação do cluster
└── Makefile              # fmt / validate / plan / apply / validate-cluster
```

## Quickstart

```bash
# 0. Pré-requisitos: terraform >= 1.11, aws cli v2 autenticada, kubectl
#    (detalhes: docs/01-pre-requisitos.md)

# 1. Backend remoto do state
./scripts/bootstrap-backend.sh minha-empresa-terraform-state us-east-1
cd terraform/environments/dev
cp backend.hcl.example backend.hcl        # edite o nome do bucket
terraform init -backend-config=backend.hcl

# 2. Revise terraform.tfvars (região, CIDRs de acesso, access entries)

# 3. Provisione (~15-20 min)
cd ../../..
make plan ENV=dev && make apply ENV=dev

# 4. Acesse e valide
make kubeconfig ENV=dev
make validate-cluster ENV=dev

# 5. Deploy de exemplo
kubectl apply -f kubernetes/storage/storageclass-gp3.yaml
kubectl apply -f kubernetes/sample-app/
kubectl -n sample-app get ingress          # aguarde o ADDRESS do ALB
```

> 💰 **Custo**: ~US$ 190/mês (dev) só de existir. Para estudo, destrua no
> mesmo dia — leia antes a **ordem de destruição** em
> [docs/09-validacao-operacao.md](docs/09-validacao-operacao.md).

## Documentação

| # | Guia | Conteúdo |
|---|---|---|
| 01 | [Pré-requisitos](docs/01-pre-requisitos.md) | ferramentas, credenciais, backend, custos |
| 02 | [Rede](docs/02-rede.md) | topologia, dimensionamento de CIDR, tags de descoberta, NAT |
| 03 | [Cluster e nodes](docs/03-cluster-eks.md) | KMS, logs, access entries, launch template, SGs, Spot |
| 04 | [IRSA](docs/04-irsa.md) | como funciona, trust policy, IRSA vs Pod Identity |
| 05 | [Add-ons](docs/05-addons.md) | managed add-ons, ALB Controller, EBS CSI, autoscaling, Karpenter |
| 06 | [Observabilidade](docs/06-observabilidade.md) | logs, Container Insights, alarmes, Prometheus/Grafana |
| 07 | [Segurança](docs/07-seguranca.md) | defesa em profundidade, segredos, hardening |
| 08 | [Deploy de aplicações](docs/08-deploy-aplicacoes.md) | exemplos guiados, TLS, GitOps |
| 09 | [Validação e operação](docs/09-validacao-operacao.md) | troubleshooting, upgrades, destruição |

## Decisões de arquitetura (resumo)

- **Módulos próprios, recursos explícitos** — o objetivo é referência e
  domínio de cada peça. Em projetos reais, os módulos
  [terraform-aws-modules](https://github.com/terraform-aws-modules) são uma
  alternativa madura e mais densa em features.
- **Access Entries em vez de aws-auth** — autenticação auditável e sem o
  risco clássico de se trancar fora do cluster.
- **Cluster Autoscaler (pedido do escopo) com Karpenter documentado** como
  evolução — ver [docs/05-addons.md](docs/05-addons.md).
- **Um root por ambiente** (dev/prod) com states separados — blast radius
  contido; promoção de mudanças é um diff entre diretórios.
- **Tudo pinado** (providers, charts, add-ons) — builds reproduzíveis;
  upgrades são commits deliberados, revisados no plan.

## Licença

[MIT](LICENSE)
