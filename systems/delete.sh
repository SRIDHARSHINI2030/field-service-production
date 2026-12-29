#!/usr/bin/env bash
# Deletes a system with everything in it and looks whether something was left behind:  delete.sh live
set -euo pipefail
cd "$(dirname "$0")"
system=$1
terraform workspace select "$system" >/dev/null
# What is inside goes with the cluster. Taking it out piece by piece first would wait for each piece, and a system in
# which something hangs could not be deleted.
for part in helm_release.start helm_release.argo_cd; do
  if grep -qx "$part" <<<"$(terraform state list)"; then terraform state rm "$part" >/dev/null; fi
done
terraform destroy -input=false -auto-approve -var-file="$system.tfvars" | ./quiet.sh

rm -f "$system.kubeconfig" "$system.release.kubeconfig"

left=$(terraform state list; docker ps -aq --filter "label=io.x-k8s.kind.cluster=$system")
if [ -n "$left" ]; then
  echo "Something was left behind: $left"
  exit 1
fi
echo "Nothing is left of $system."
