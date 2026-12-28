#!/usr/bin/env bash
# Writes down the state of a system, for finding out later why something failed:  state.sh live <folder>
system=$1 folder=$2
KUBECONFIG="$(cd "$(dirname "$0")/../systems" && pwd)/$system.kubeconfig"
export KUBECONFIG
mkdir -p "$folder"
kubectl get nodes,pods -A -o wide >"$folder/pods.txt" 2>&1
kubectl get events -A --sort-by=.lastTimestamp >"$folder/events.txt" 2>&1
kubectl -n argocd get applications -o yaml >"$folder/applications.yaml" 2>&1
kubectl top pods -A >"$folder/use.txt" 2>&1
kubectl get pods -A --no-headers | awk '{print $1, $2}' | while read -r space pod; do
  # The script with the made-up data shows the password that it has set.
  kubectl -n "$space" logs "$pod" --all-containers --prefix --tail=400 2>&1 | sed 's/\(Password for all of them: \).*/\1.../' >"$folder/log_${space}_$pod.txt"
done
docker stats --no-stream >"$folder/machine.txt" 2>&1
free -m >>"$folder/machine.txt"
df -h / >>"$folder/machine.txt"
