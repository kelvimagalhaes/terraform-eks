# storage — persistência com EBS CSI Driver

Demonstra provisionamento dinâmico de volumes EBS gp3 criptografados.

## Deploy e validação

```bash
kubectl apply -f kubernetes/storage/

# Os PVCs ficam Pending até o pod agendar (WaitForFirstConsumer) — é esperado.
kubectl get pvc,pv
kubectl get pods -l app.kubernetes.io/name=storage-demo

# Persistência: os dados sobrevivem à recriação do pod.
kubectl delete pod storage-demo-0
kubectl exec storage-demo-0 -- cat /data/heartbeat.log   # histórico preservado
```

## Expansão de volume

```bash
kubectl patch pvc data-storage-demo-0 -p '{"spec":{"resources":{"requests":{"storage":"10Gi"}}}}'
```

## Conceitos importantes

- **EBS = ReadWriteOnce e por AZ**: um volume atende um node por vez e não
  cruza AZs. Para acesso compartilhado multi-AZ (RWX), use EFS + EFS CSI Driver.
- **`WaitForFirstConsumer`** evita o clássico problema de volume criado numa AZ
  e pod agendado em outra.
- Snapshots automatizados: AWS Backup ou VolumeSnapshots do CSI.

## Limpeza

```bash
kubectl delete -f kubernetes/storage/
kubectl delete pvc -l app.kubernetes.io/name=storage-demo  # PVCs de StatefulSet não são removidos automaticamente
```
