# 05 — Add-ons e componentes de plataforma

Código: [`terraform/modules/addons`](../terraform/modules/addons/)

## EKS Managed Add-ons

`vpc-cni`, `kube-proxy` e `coredns` já vêm instalados em qualquer cluster,
mas em versão "default" não gerenciada. Adotá-los como `aws_eks_addon`
(`resolve_conflicts_on_create = OVERWRITE`) traz:

- **Versões visíveis e controladas** no plan do Terraform.
- **IRSA**: o `vpc-cni` roda com role própria — a role do node não tem
  permissões de rede (confira: não anexamos `AmazonEKS_CNI_Policy` ao node).
- **Configuração declarativa**: o CoreDNS usa `configuration_values` para
  autoscaling (2–10 réplicas).

O `aws-ebs-csi-driver` **não** vem por padrão e é obrigatório para volumes
persistentes desde o EKS 1.23.

## AWS Load Balancer Controller

O componente que conecta Kubernetes ao Elastic Load Balancing:

- `Ingress` (class `alb`) → **Application Load Balancer** (L7: HTTP, TLS,
  path/host routing, WAF).
- `Service type LoadBalancer` → **NLB** (L4).

### Como um Ingress vira ALB

1. Você aplica um Ingress com `ingressClassName: alb`.
2. O controller (deployment em `kube-system`, 2 réplicas, IRSA) chama as APIs
   do ELB e cria ALB + target groups + listeners.
3. As subnets são escolhidas pelas tags de descoberta
   (`kubernetes.io/role/elb` — ver [02-rede.md](02-rede.md)).
4. Com `target-type: ip`, o ALB aponta **direto para os IPs dos pods**
   (possível porque o VPC CNI dá IPs de VPC aos pods) — sem hop de NodePort,
   health checks por pod.

Anotações essenciais no [exemplo do sample-app](../kubernetes/sample-app/ingress.yaml):
scheme, target-type, health check, TLS via ACM e `group.name` (N Ingress → 1
ALB, grande economia).

### Política IAM

A política oficial do projeto (~250 linhas), versionada em
`terraform/modules/addons/policies/`. Trate-a como dependência: atualize
junto com o chart (instruções no README do módulo).

## EBS CSI Driver + StorageClass gp3

O driver provisiona volumes EBS sob demanda quando um PVC é criado. A
StorageClass recomendada está em
[`kubernetes/storage/storageclass-gp3.yaml`](../kubernetes/storage/storageclass-gp3.yaml):

- `type: gp3` + `encrypted: "true"` — mais barato que gp2 e criptografado.
- `volumeBindingMode: WaitForFirstConsumer` — o volume nasce na AZ do pod
  (evita pod numa AZ e volume noutra, que nunca montaria).
- `allowVolumeExpansion: true` — crescer PVC sem recriar.

Lembre: **EBS é RWO e single-AZ**. Para RWX multi-AZ, use EFS CSI Driver.

## Metrics Server

Agrega métricas de CPU/memória dos kubelets e as expõe na Metrics API —
alimenta `kubectl top` e o **HPA**. Instalado com 2 réplicas + PDB. Não é
solução de observabilidade (não armazena histórico) — ver
[06-observabilidade.md](06-observabilidade.md).

## Cluster Autoscaler

Fecha o ciclo do autoscaling:

```
carga ↑ → HPA cria pods → pods Pending (sem capacidade)
      → Cluster Autoscaler aumenta o ASG do node group → node novo → pods agendam
carga ↓ → nodes ociosos ~10min → drain respeitando PDBs → scale-in
```

Pontos de atenção implementados:

- **Auto-discovery por tags** `k8s.io/cluster-autoscaler/*` (MNGs já as
  aplicam nos ASGs automaticamente).
- **Versão da imagem acompanha a minor do cluster** (derivada de
  `cluster_version` no módulo).
- **Menor privilégio real**: `SetDesiredCapacity`/`TerminateInstance...` só
  em ASGs com a tag do próprio cluster.
- `expander=least-waste`, `balance-similar-node-groups=true`.

### E o Karpenter?

O Karpenter é o sucessor natural: provisiona instâncias diretamente (sem
ASG), escolhe o tipo ideal por pod pendente, consolida nodes e reage em
segundos. Recomendação: **domine este stack primeiro** (é o que a maioria das
empresas roda hoje), e avalie Karpenter como evolução — a migração convive
bem (Karpenter para workloads, um MNG pequeno para o próprio Karpenter e
add-ons).

**Próximo passo:** [06 — Observabilidade](06-observabilidade.md)
