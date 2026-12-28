#!/usr/bin/env bash
# Deletes a system with everything in it and looks whether something was left behind:  delete.sh live
set -euo pipefail
cd "$(dirname "$0")"
system=$1
terraform workspace select "$system" >/dev/null
terraform destroy -input=false -auto-approve -var-file="$system.tfvars"

rm -f "$system.kubeconfig"

left=$(terraform state list; docker ps -aq --filter "label=io.x-k8s.kind.cluster=$system")
if [ -n "$left" ]; then
  echo "Something was left behind: $left"
  exit 1
fi
echo "Nothing is left of $system."
