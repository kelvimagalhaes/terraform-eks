# sample-app — deploy padrão de produção

Aplicação de exemplo ([podinfo](https://github.com/stefanprodan/podinfo)) com
todos os padrões esperados em produção:

| Arquivo | O que demonstra |
|---|---|
| `namespace.yaml` | Namespace com Pod Security Standards (`restricted`) |
| `deployment.yaml` | Probes, requests/limits, securityContext, topology spread entre AZs |
| `service.yaml` | ClusterIP consumido pelo Ingress via target-type `ip` |
| `ingress.yaml` | ALB internet-facing, health check, TLS/ACM e ALB compartilhado (comentados) |
| `hpa.yaml` | Autoscaling horizontal por CPU com janela de estabilização |
| `pdb.yaml` | Proteção contra disrupções voluntárias (drains, scale-down) |

## Deploy

```bash
kubectl apply -f kubernetes/sample-app/
kubectl -n sample-app rollout status deploy/sample-app
kubectl -n sample-app get ingress   # aguarde o ADDRESS (~2 min)
curl http://<ADDRESS>
```

## Teste do HPA

```bash
kubectl -n sample-app run load --rm -it --image=busybox --restart=Never -- \
  /bin/sh -c "while true; do wget -q -O- http://sample-app.sample-app/; done"
# Em outro terminal:
kubectl -n sample-app get hpa -w
```

## Limpeza

```bash
kubectl delete -f kubernetes/sample-app/
```

> Sempre delete o Ingress **antes** de destruir a infraestrutura — o ALB é
> criado pelo controller fora do Terraform e ficaria órfão.
