#!/usr/bin/env bash
# Changes five things in a running system by hand and measures how long it takes until all of them are as Git
# says again.  by_hand_changes.sh live
set -euo pipefail
cd "$(dirname "$0")/../systems"
KUBECONFIG=$PWD/$1.kubeconfig
export KUBECONFIG
k() { kubectl -n website "$@"; }

port() { k get service website -o jsonpath='{.spec.ports[0].port}'; }
copies() { k get deployment website -o jsonpath='{.spec.replicas}'; }
cookie() { k get deployment website -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="SECURE_COOKIE")].value}'; }
route() { k get httproute website -o name 2>/dev/null || true; }
rights() { k get role make-secrets -o jsonpath='{.rules[0].verbs}'; }
as_git_says() { [ "$(port) $(copies) $(cookie) $(route) $(rights)" = "$before" ]; }

before="$(port) $(copies) $(cookie) $(route) $(rights)"
start=$(date +%s.%N)
k patch service website --type json -p '[{"op":"replace","path":"/spec/ports/0/port","value":81}]'
k scale deployment website --replicas=5
k set env deployment/website SECURE_COOKIE=yes
k delete httproute website
k patch role make-secrets --type json -p '[{"op":"replace","path":"/rules/0/verbs","value":["*"]}]'
as_git_says && { echo "Nothing was changed, so this measures nothing"; exit 1; }

until as_git_says; do
  if (($(date +%s) - ${start%.*} > 300)); then
    kubectl -n argocd get application website -o jsonpath='{.status.conditions}{"\n"}'
    echo "After 5 minutes it is still: $(port) $(copies) $(cookie) $(route) $(rights)"
    exit 1
  fi
  sleep 0.5
done
printf 'Five changes by hand were put back after %.1f s\n' "$(echo "$(date +%s.%N) - $start" | bc)"
