#!/usr/bin/env bash
# Was somebody called for this?  was_called.sh live ReleaseTakenBack 2026-12-29T09:34:00
set -euo pipefail
system=$1 alert=$2 since=$3
KUBECONFIG="$(cd "$(dirname "$0")/../systems" && pwd)/$system.kubeconfig"
export KUBECONFIG
for _ in $(seq 60); do
  call=$(kubectl -n monitoring exec deploy/phone -- wget -qO- http://127.0.0.1:8080 2>/dev/null |
    jq -r --arg alert "$alert" --arg since "$since" '[.[] | select(.alert == $alert and .status == "firing" and .at >= $since)][0] | select(. != null) | "\(.at[11:19]) \(.alert) (\(.level)): \(.text)"')
  if [ -n "$call" ]; then echo "Called: $call"; exit; fi
  sleep 1
done
echo "Nobody was called for $alert."
exit 1
