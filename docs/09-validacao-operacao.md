# 09 — Validação, operação e ciclo de vida

## Validação pós-provisionamento

```bash
make validate-cluster ENV=dev
```

O script [`scripts/validate-cluster.sh`](../scripts/validate-cluster.sh)
verifica: cluster ACTIVE, API acessível, nodes Ready, os 4 managed add-ons,
os deployments de plataforma, a Metrics API, a StorageClass e a IngressClass
`alb`. Saída com contagem de ✅/❌ e exit code para uso em pipeline.

## Troubleshooting dos problemas mais comuns

| Sintoma | Causa provável | Diagnóstico |
|---|---|---|
| Pod `Pending` | sem capacidade / sem IP na subnet / taint sem toleration | `kubectl describe pod` (eventos) |
| Node não entra no cluster | SG bloqueando 443 para o control plane, subnet sem rota | `aws eks describe-nodegroup` (health issues) |
| Ingress sem ADDRESS | ALB Controller sem permissão/subnets sem tag | `kubectl -n kube-system logs deploy/aws-load-balancer-controller` |
| PVC `Pending` para sempre | EBS CSI ausente ou IRSA quebrada | `kubectl describe pvc`; `kubectl -n kube-system logs deploy/ebs-csi-controller -c csi-provisioner` |
| `kubectl` → `Unauthorized` | sem access entry para sua role | `aws eks list-access-entries --cluster-name <c>` |
| Autoscaler não escala | ASG no max / política IAM / pods sem requests | `kubectl -n kube-system logs deploy/cluster-autoscaler` |

## Upgrades de versão do Kubernetes

O EKS suporta cada minor por ~14 meses (depois força upgrade ou cobra
suporte estendido — `support_type`). Processo, **sempre um minor por vez**:

1. **Leia os changelogs** (EKS release notes + APIs deprecadas no Kubernetes).
2. **Control plane**: `cluster_version = "1.35"` → `terraform apply`
   (~10 min, sem downtime de workloads).
3. **Add-ons**: novo `apply` — os `data aws_eks_addon_version` resolvem as
   versões compatíveis com a nova minor (revise o plan!).
4. **Nodes**: o `version` dos node groups acompanha `cluster_version` → o
   MNG faz rolling update respeitando PDBs (`max_unavailable_percentage`).
5. Valide: `make validate-cluster`.

Teste o ciclo completo em dev antes de prod — é exatamente para isso que os
dois ambientes existem.

## Destruição (a ordem importa!)

O erro clássico: `terraform destroy` direto → a VPC **trava** porque ALBs e
ENIs criados pelo ALB Controller (fora do Terraform) ainda existem.

```bash
# 1. Delete tudo que cria recursos AWS por fora:
kubectl delete ingress --all -A
kubectl delete svc --field-selector spec.type=LoadBalancer -A
kubectl delete pvc --all -A        # se quiser remover os volumes EBS

# 2. Aguarde os ALBs sumirem do console/CLI:
aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'

# 3. Agora sim:
make destroy ENV=dev
```

## Rotina operacional sugerida

- **Semanal**: revisar `terraform plan` limpo (drift), pods em CrashLoop,
  saturação de IPs por subnet.
- **Mensal**: atualizar versões de charts/add-ons em dev (Renovate ajuda),
  revisar custos (Cost Explorer filtrado pela tag `Project`).
- **Trimestral**: exercitar o upgrade de minor em dev; revisar access
  entries e roles IRSA órfãs.

## Limitações conhecidas deste repositório (por design)

- `terraform destroy` completo exige o procedimento acima (ALBs fora do TF).
- Cluster e releases Helm no mesmo state: prático e adequado para a maioria
  dos casos; em escala muito grande, times separam "cluster" e "plataforma"
  em states distintos.
- Autenticação do provider helm usa `aws eks get-token` — o `apply` precisa
  de rede até o endpoint da API (VPN/runner na VPC se o endpoint for privado).
