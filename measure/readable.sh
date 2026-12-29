#!/usr/bin/env bash
# Can everything that we give to Kubernetes be put together? Asked before a system is made from it.
set -euo pipefail
cd "$(dirname "$0")/.."
for part in parts/*/; do
  if [ -f "$part/Chart.yaml" ]; then
    helm template "$(basename "$part")" "$part" --include-crds >/dev/null
  elif [ -f "$part/kustomization.yaml" ]; then
    kubectl kustomize "$part" >/dev/null
  else
    # Plain files, taken as they are.
    ls "$part"*.yaml >/dev/null
  fi
  echo "$part"
done
for system in test live; do
  kubectl kustomize "website/$system" >/dev/null
  helm template apps --set "system=$system,repository=https://example.com,revision=main" >/dev/null
  echo "website/$system"
done
kubectl kustomize made-up-work >/dev/null
echo made-up-work/
