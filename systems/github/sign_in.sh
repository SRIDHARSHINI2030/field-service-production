#!/usr/bin/env bash
# kubectl asks this script for a way to sign in, whenever it needs one. The script asks GitHub for a signed statement about
# this run and hands it on. It is kept for as long as it is good and never leaves the machine of the run.
set -euo pipefail
kept=${RUNNER_TEMP:-/tmp}/sign-in.json
if [ -s "$kept" ] && [ "$(jq -r '.status.expirationTimestamp | fromdate' "$kept")" -gt $(($(date +%s) + 30)) ]; then
  cat "$kept"
  exit
fi
umask 077
statement=$(curl -sSf -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=field-service-production" | jq -r .value)
until=$(jq -rR 'split(".")[1] | gsub("-"; "+") | gsub("_"; "/") | @base64d | fromjson | .exp' <<<"$statement")
jq -n --arg token "$statement" --arg until "$(date -u -d "@$until" +%Y-%m-%dT%H:%M:%SZ)" \
  '{apiVersion: "client.authentication.k8s.io/v1", kind: "ExecCredential", status: {token: $token, expirationTimestamp: $until}}' | tee "$kept"
