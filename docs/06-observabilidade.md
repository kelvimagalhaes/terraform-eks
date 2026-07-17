# 06 — Observabilidade

## O que já vem implementado

### Logs do control plane (sempre)

Os cinco streams (`api`, `audit`, `authenticator`, `controllerManager`,
`scheduler`) em CloudWatch Logs, com retenção controlada. Consultas úteis no
Logs Insights:

```
# Quem deletou recursos no cluster? (stream de audit)
fields @timestamp, user.username, verb, objectRef.resource, objectRef.name
| filter verb = "delete"
| sort @timestamp desc
```

### Container Insights (prod)

O add-on `amazon-cloudwatch-observability`
(`enable_cloudwatch_observability = true`) instala CloudWatch agent +
Fluent Bit com IRSA e entrega:

- **Métricas** de cluster/node/pod/container em dashboards prontos
  (CloudWatch > Container Insights).
- **Logs de aplicação** (stdout/stderr de todos os pods) em
  `/aws/containerinsights/<cluster>/application`.
- **Performance events** para correlação.

Custo: cobrado por métrica/GB ingerido — em clusters grandes, avalie filtrar
logs no Fluent Bit.

### Metrics Server (sempre)

`kubectl top` + HPA. Sem histórico — é sinal em tempo real.

## Alarmes mínimos recomendados

Crie (idealmente via Terraform, módulo futuro) alarmes para:

| Sinal | Fonte | Por quê |
|---|---|---|
| `cluster_failed_node_count > 0` | Container Insights | node fora do ar |
| `node_cpu_utilization > 80%` sustentado | Container Insights | saturação — autoscaler no limite? |
| `node_filesystem_utilization > 80%` | Container Insights | disco de node cheio mata pods |
| Pods em `CrashLoopBackOff` | Container Insights / logs | deploy quebrado |
| Erros 5xx do ALB (`HTTPCode_ELB_5XX_Count`) | métricas do ALB | usuários afetados |
| `TargetResponseTime` p99 | métricas do ALB | latência |

## Caminho Prometheus/Grafana (padrão de mercado)

Para observabilidade mais rica que o Container Insights (e portável entre
clouds), o stack usual é:

- **kube-prometheus-stack** (Helm): Prometheus + Alertmanager + Grafana +
  dashboards e rules prontos para Kubernetes.
- **Amazon Managed Prometheus (AMP) + Amazon Managed Grafana (AMG)**: mesmo
  ecossistema, sem operar o armazenamento — o coletor envia via
  `remote_write` com IRSA.
- **Loki** ou **OpenSearch** para logs, **Tempo/X-Ray** para traces.

Sugestão de adoção incremental: comece com Container Insights (já pronto
neste repositório), adicione kube-prometheus-stack quando o time precisar de
alerting fino e dashboards custom, e migre o armazenamento para AMP quando a
retenção/escala doer.

## De onde vêm os sinais de cada camada

| Camada | Ferramenta |
|---|---|
| AWS (ALB, NAT, EBS, NAT...) | CloudWatch metrics nativas |
| Control plane | logs do control plane + métricas `apiserver_*` |
| Nodes | Container Insights / node-exporter |
| Workloads | Container Insights / kube-state-metrics + scraping da app |
| Rede | VPC Flow Logs (prod) |
| Auditoria de API AWS | CloudTrail |

**Próximo passo:** [07 — Segurança](07-seguranca.md)
