# 08 — Deploy de aplicações

Roteiro prático usando os exemplos de [`kubernetes/`](../kubernetes/).
Pré-requisito: cluster aplicado e `make kubeconfig ENV=dev` executado.

## 1. Smoke test do ALB — game-2048 (2 min)

```bash
kubectl apply -f kubernetes/game-2048/manifests.yaml
kubectl -n game-2048 get ingress -w        # aguarde o ADDRESS
curl -I http://<ADDRESS>                   # HTTP 200 → Ingress + ALB ok
kubectl delete -f kubernetes/game-2048/manifests.yaml
```

O que aconteceu: o ALB Controller viu o Ingress, criou um ALB nas subnets
públicas (descobertas por tag) e registrou os **IPs dos pods** no target group
(`target-type: ip`).

## 2. Deploy padrão de produção — sample-app

```bash
kubectl apply -f kubernetes/sample-app/
kubectl -n sample-app rollout status deploy/sample-app
kubectl -n sample-app get ingress
```

Estude os manifestos — cada um demonstra um requisito de produção
(tabela no [README do exemplo](../kubernetes/sample-app/README.md)):
probes, requests/limits, securityContext restrito, espalhamento entre AZs,
HPA com estabilização e PDB.

### TLS de verdade

1. Emita/valide um certificado no **ACM** para seu domínio.
2. Descomente as anotações TLS no `ingress.yaml` (listener 443, redirect,
   `certificate-arn`).
3. Aponte o DNS: CNAME para o hostname do ALB — ou instale **ExternalDNS**
   (com IRSA) para gerenciar os registros do Route 53 automaticamente a
   partir dos Ingress.

### Fluxo completo do tráfego

```
usuário → Route53 → ALB (subnets públicas, TLS/ACM, WAF opcional)
        → target group (IPs dos pods, health check /readyz)
        → pod (subnets privadas)
```

## 3. Storage persistente

Ver [`kubernetes/storage/README.md`](../kubernetes/storage/README.md):
StorageClass gp3 default, StatefulSet com `volumeClaimTemplates`, teste de
persistência e expansão de volume.

## 4. IRSA para a sua aplicação

Ver [`kubernetes/irsa-demo/README.md`](../kubernetes/irsa-demo/README.md) —
fluxo completo Terraform → ServiceAccount → verificação com
`sts get-caller-identity`.

## 5. Autoscaling fim a fim

```bash
# gere carga (ver README do sample-app) e observe as três camadas:
kubectl -n sample-app get hpa -w          # HPA cria pods
kubectl get pods -n sample-app -o wide -w # pods Pending se faltar node
kubectl get nodes -w                      # Cluster Autoscaler cria nodes
```

## Além do kubectl apply (o caminho da empresa)

`kubectl apply` de manifestos é o degrau didático. O passo seguinte:

- **Helm chart próprio** por serviço (templating de imagem/replicas/env por
  ambiente).
- **GitOps com ArgoCD ou Flux**: o Git como fonte de verdade; o cluster puxa
  e reconcilia — sem `kubectl` manual em produção, com diff, histórico e
  rollback auditáveis.
- **CI/CD**: pipeline constrói a imagem → push no ECR → bump de tag no repo
  GitOps → ArgoCD sincroniza.

A infraestrutura deste repositório é a base sobre a qual esse fluxo se monta.

**Próximo passo:** [09 — Validação e operação](09-validacao-operacao.md)
