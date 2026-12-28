#!/usr/bin/env bash
# Looks at a system the way its users do: a dispatcher signs in and sees the board of the branch.  works.sh live
set -euo pipefail
system=$1
cd "$(dirname "$0")/../systems"
export KUBECONFIG=$PWD/$system.kubeconfig
address=$(terraform output -raw address)
password=$(kubectl -n website get secret made-up-work -o jsonpath='{.data.DEMO_PASSWORD}' | base64 -d)
cookies=$(mktemp)
trap 'rm -f "$cookies"' EXIT

code=$(curl -s -o /dev/null -w '%{http_code}' -c "$cookies" -H "Origin: $address" -H 'Content-Type: application/json' \
  -d "{\"email\":\"dispatcher1.louisville@example.com\",\"password\":\"$password\"}" "$address/api/sign-in")
[ "$code" = 200 ] || { echo "Signing in gave $code"; exit 1; }
board=$(curl -sf -b "$cookies" "$address/board")
[[ $board == *Louisville* ]] || { echo "The board does not show the branch"; exit 1; }

main=$(kubectl -n website get cluster database -o jsonpath='{.status.currentPrimary}')
jobs=$(kubectl -n website exec "$main" -c postgres -- psql -Atq field_service -c 'select count(*) from job')
[ "$jobs" -ge 250000 ] || { echo "Only $jobs jobs in the database"; exit 1; }
echo "A dispatcher can work. $jobs jobs in the database."
