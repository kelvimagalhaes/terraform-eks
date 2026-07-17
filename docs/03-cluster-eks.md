# 03 — Cluster EKS e Node Groups

Código: [`terraform/modules/eks`](../terraform/modules/eks/) e
[`terraform/modules/node-group`](../terraform/modules/node-group/)

## Control plane

O EKS gerencia API server, etcd, scheduler e controller-manager em conta da
AWS, com SLA de 99,95%. Nossas responsabilidades — e como o módulo as cobre:

### Criptografia de Secrets (KMS)

`encryption_config` com CMK dedicada (rotação anual automática). Sem isso,
um acesso indevido a backup do etcd expõe todos os Secrets em claro. **Não
pode ser desabilitado depois de criado** — por isso é padrão desde o início.

### Logs do control plane

Os cinco tipos (`api`, `audit`, `authenticator`, `controllerManager`,
`scheduler`) vão para CloudWatch Logs. O log group é **pré-criado pelo
Terraform** para controlar retenção (30d dev / 90d prod) — se o EKS o criar,
fica sem expiração (custo crescente para sempre).

O log `audit` responde "quem fez o quê no cluster" — requisito de qualquer
investigação de incidente.

### Acesso ao endpoint da API

| Configuração | Uso |
|---|---|
| `endpoint_private_access = true` | sempre — nodes falam com a API por dentro da VPC |
| `endpoint_public_access = true` + `public_access_cidrs` restrito | padrão pragmático: kubectl do escritório/VPN |
| `endpoint_public_access = false` | mais seguro; exige VPN/bastion/runner na VPC (inclusive para o próprio Terraform aplicar os charts Helm) |

### Autenticação: Access Entries (modo `API`)

O modelo antigo (`aws-auth` ConfigMap) era frágil: um erro de edição trancava
todo mundo para fora do cluster. Com `authentication_mode = "API"`:

- Permissões são **recursos AWS** (`aws_eks_access_entry`) — auditáveis via
  CloudTrail, gerenciáveis por IaC, sem tocar em ConfigMap.
- Políticas gerenciadas prontas: `AmazonEKSClusterAdminPolicy`,
  `AmazonEKSAdminPolicy`, `AmazonEKSEditPolicy`, `AmazonEKSViewPolicy`.
- Escopo por namespace: dá `Edit` só nos namespaces do time, por exemplo.

```hcl
access_entries = {
  devs = {
    principal_arn     = "arn:aws:iam::111122223333:role/Developers"
    policy_arn        = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
    access_scope_type = "namespace"
    namespaces        = ["app-frontend", "app-backend"]
  }
}
```

### IRSA (OIDC provider)

Criado no módulo `eks` e explicado em detalhe em [04-irsa.md](04-irsa.md).

## Node Groups

### Por que Managed Node Groups (MNG)?

A AWS gerencia o ciclo de vida (AMI, bootstrap, drain em updates e o
cordon/drain gracioso em interrupções de Spot). Comparado a self-managed
nodes, elimina uma classe inteira de trabalho operacional. MNGs também
recebem automaticamente as tags de auto-discovery do Cluster Autoscaler.

### Launch template próprio — o "porquê" de cada controle

| Controle | Motivo |
|---|---|
| `http_tokens = "required"` (IMDSv2) | bloqueia roubo de credenciais da role do node via SSRF — vetor clássico de ataque em nuvem |
| gp3 criptografado | dados em repouso protegidos; gp3 é ~20% mais barato que gp2 |
| SG compartilhado dos nodes | regras explícitas e versionadas (ver abaixo) em vez do SG implícito do cluster |
| SSM em vez de SSH | acesso auditado via Session Manager; porta 22 fechada, sem gestão de chaves |
| AL2023 | AMI atual do EKS (AL2 foi descontinuada) |

### Security groups — quem fala com quem

```
control plane (SG do cluster) ──443,1025-65535──▶ nodes (SG compartilhado)
nodes ──443──▶ control plane
nodes ◀──tudo──▶ nodes          (pods, DNS, CNI)
nodes ──▶ internet (egress)     (imagens, APIs AWS)
```

A regra `1025-65535` cobre kubelet (10250) e extension API servers
(metrics-server em 4443, webhooks etc.).

### On-demand + Spot (prod)

- **general** (on-demand): add-ons de sistema e workloads sensíveis.
- **spot**: ~70% mais barato; vários `instance_types` similares para
  maximizar pools de capacidade. Workloads devem tolerar interrupção de 2 min.
  Para reservar os nodes Spot a quem declarar toleration, descomente o taint
  no `main.tf` de prod.

### Detalhes finos que evitam dor

- `ignore_changes = [desired_size]`: o Cluster Autoscaler manda no tamanho;
  sem isso, cada `apply` reverteria o cluster ao tamanho inicial.
- `version = var.cluster_version` no node group: upgrades de node são
  disparados pelo Terraform, de forma controlada e visível no plan.
- `max_unavailable_percentage = 33`: rolling update dos nodes em ondas.

**Próximo passo:** [04 — IRSA](04-irsa.md)
