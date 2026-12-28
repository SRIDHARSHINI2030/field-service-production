#!/usr/bin/env bash
# Waits until everything in a system is as Git says and healthy, and the website answers:  wait.sh live
set -euo pipefail
cd "$(dirname "$0")"
system=$1
export KUBECONFIG=$PWD/$system.kubeconfig
address=$(terraform output -raw address)
until_when=$((SECONDS + ${PATIENCE:-1200}))
last=""

while true; do
  now=$(kubectl -n argocd get applications -o json 2>/dev/null |
    jq -r '.items | sort_by(.metadata.name)[] | "\(.metadata.name) \(.status.sync.status // "-") \(.status.health.status // "-")"' || true)
  if [ "$now" != "$last" ]; then
    printf '%5ss  %s\n' "$SECONDS" "$(tr '\n' ',' <<<"$now" | sed 's/,$//; s/,/, /g')"
    last=$now
  fi
  # The made-up work is the last step, so it has to be in the list before the list can be complete.
  if grep -q '^made-up-work ' <<<"$now" && ! grep -qv ' Synced Healthy$' <<<"$now" && curl -sf "$address/api/ready" >/dev/null; then
    echo "$system works after $SECONDS seconds: $address"
    exit 0
  fi
  if [ "$SECONDS" -gt "$until_when" ]; then
    echo "$system does not work after $SECONDS seconds."
    exit 1
  fi
  sleep 2
done
