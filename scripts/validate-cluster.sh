#!/usr/bin/env bash
# ==============================================================================
# Suíte de validação pós-provisionamento do cluster EKS.
#
# Uso: ./scripts/validate-cluster.sh <cluster-name> <região>
#      (ou: make validate-cluster ENV=dev)
#
# Verifica: acesso à API, nodes, managed add-ons, componentes de plataforma
# (ALB Controller, CoreDNS, Metrics Server, Cluster Autoscaler), API de
# métricas e StorageClass.
# ==============================================================================
set -uo pipefail

CLUSTER="${1:?Uso: $0 <cluster-name> <região>}"
REGION="${2:?Uso: $0 <cluster-name> <região>}"

PASS=0
FAIL=0

ok()   { echo "  ✅ $1"; PASS=$((PASS + 1)); }
bad()  { echo "  ❌ $1"; FAIL=$((FAIL + 1)); }
info() { echo; echo "== $1"; }

info "Configurando kubeconfig"
if aws eks update-kubeconfig --name "${CLUSTER}" --region "${REGION}" > /dev/null; then
  ok "kubeconfig configurado para ${CLUSTER} (${REGION})"
else
  bad "Falha ao configurar kubeconfig — verifique credenciais e access entries"
  exit 1
fi

info "Cluster e API server"
STATUS=$(aws eks describe-cluster --name "${CLUSTER}" --region "${REGION}" --query 'cluster.status' --output text)
[ "${STATUS}" = "ACTIVE" ] && ok "Cluster ACTIVE" || bad "Cluster em estado ${STATUS}"
kubectl version > /dev/null 2>&1 && ok "API server acessível" || bad "API server inacessível"

info "Nodes"
TOTAL=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)
READY=$(kubectl get nodes --no-headers 2>/dev/null | grep -c ' Ready') || true
if [ "${TOTAL}" -gt 0 ] && [ "${READY}" = "${TOTAL}" ]; then
  ok "${READY}/${TOTAL} nodes Ready"
else
  bad "${READY}/${TOTAL} nodes Ready"
  kubectl get nodes
fi

info "Managed add-ons"
for ADDON in vpc-cni kube-proxy coredns aws-ebs-csi-driver; do
  ST=$(aws eks describe-addon --cluster-name "${CLUSTER}" --region "${REGION}" \
    --addon-name "${ADDON}" --query 'addon.status' --output text 2>/dev/null)
  [ "${ST}" = "ACTIVE" ] && ok "${ADDON}: ACTIVE" || bad "${ADDON}: ${ST:-ausente}"
done

info "Componentes de plataforma (kube-system)"
for DEPLOY in coredns aws-load-balancer-controller metrics-server cluster-autoscaler; do
  if kubectl -n kube-system get deploy "${DEPLOY}" > /dev/null 2>&1; then
    if kubectl -n kube-system rollout status "deploy/${DEPLOY}" --timeout=120s > /dev/null 2>&1; then
      ok "${DEPLOY}: disponível"
    else
      bad "${DEPLOY}: réplicas indisponíveis"
    fi
  else
    bad "${DEPLOY}: deployment não encontrado"
  fi
done

info "API de métricas (Metrics Server)"
if kubectl top nodes > /dev/null 2>&1; then
  ok "kubectl top nodes funcional"
else
  bad "API de métricas indisponível (aguarde ~1 min após a instalação e tente de novo)"
fi

info "Storage"
if kubectl get storageclass gp3 > /dev/null 2>&1; then
  ok "StorageClass gp3 presente"
else
  bad "StorageClass gp3 ausente — aplique kubernetes/storage/storageclass-gp3.yaml"
fi

info "IngressClass"
if kubectl get ingressclass alb > /dev/null 2>&1; then
  ok "IngressClass alb registrada (ALB Controller operante)"
else
  bad "IngressClass alb ausente"
fi

echo
echo "======================================"
echo " Resultado: ${PASS} ok, ${FAIL} falhas"
echo "======================================"
[ "${FAIL}" -eq 0 ]
