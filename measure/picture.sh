#!/usr/bin/env bash
# Takes a picture of the dashboard, from a moment until now.  picture.sh <system> <website's code> <file.png> <from, in seconds>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
code=$(cd "$2" && pwd)
port=3939
kubectl --kubeconfig "$here/../systems/$1.kubeconfig" -n dashboard port-forward deploy/grafana "$port:3000" >/dev/null &
forward=$!
trap 'kill "$forward"' EXIT
for _ in $(seq 20); do curl -sf "http://localhost:$port/api/health" >/dev/null && break; sleep 1; done
node "$here/picture.mjs" "$code" "http://localhost:$port/d/website/x?kiosk&from=${4}000&to=$(date +%s)000&timezone=utc" "$3"
