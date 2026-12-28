#!/usr/bin/env bash
# Makes a full backup now and waits until it is complete:  backup_now.sh live
set -euo pipefail
KUBECONFIG="$(cd "$(dirname "$0")" && pwd)/$1.kubeconfig"
export KUBECONFIG
database=$(kubectl -n website get configmap versions -o jsonpath='{.data.database}')
name=now-$(date -u +%Y%m%d%H%M%S)
kubectl create -f - >/dev/null <<YAML
apiVersion: postgresql.cnpg.io/v1
kind: Backup
metadata: {name: $name, namespace: website}
spec:
  cluster: {name: $database}
  method: plugin
  pluginConfiguration: {name: barman-cloud.cloudnative-pg.io}
YAML
for _ in $(seq 600); do
  state=$(kubectl -n website get backup "$name" -o json | jq -r '.status | "\(.phase // "waiting") \(.error // "")"')
  case $state in
    completed*) echo "Backup $name of $database is complete."; exit 0 ;;
    failed*) echo "Backup $name: $state"; exit 1 ;;
  esac
  sleep 1
done
echo "Backup $name is not complete after 10 minutes: $state"
exit 1
