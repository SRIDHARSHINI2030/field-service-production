# Shared by all drills. Each one is started like this, so that people work in the system while it happens:
#
#   measure/under_load.sh live <website's code> <folder for the results> measure/drills/1_container.sh live
#
# shellcheck shell=bash
set -euo pipefail
system=$1
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
export KUBECONFIG=$root/systems/$system.kubeconfig
begin=$(date +%s)
begin_text=$(date -u +%Y-%m-%dT%H:%M:%S)

say() { printf '%5ss  %s\n' "$(($(date +%s) - begin))" "$*"; }
site() { kubectl -n website "$@"; }
psql() { "$root/systems/psql.sh" "$system" "$@"; }

# Everything before this moment does not count.
now_it_happens() {
  begin=$(date +%s)
  begin_text=$(date -u +%Y-%m-%dT%H:%M:%S)
  say "$*"
}

# calls: the calls that came since it happened, one per line
calls() {
  kubectl -n monitoring exec deploy/phone -- wget -qO- http://127.0.0.1:8080 2>/dev/null |
    jq -r --arg since "$begin_text" '.[] | select(.at >= $since and .status == "firing" and .level != "none") | "\(.alert) (\(.level)): \(.text)"'
}

# phone_rings <alert>|any <seconds>: waits for a call
phone_rings() {
  local call=""
  for _ in $(seq "$2"); do
    call=$(calls | { [ "$1" = any ] && cat || grep "^$1 "; } | head -1 || true)
    if [ -n "$call" ]; then say "The phone rings. $call"; return; fi
    sleep 1
  done
  say "No call for $1 within $2 seconds."
}

# until_true <what> <seconds> <command...>
until_true() {
  local what=$1 most=$2
  shift 2
  for _ in $(seq "$most"); do
    if "$@" >/dev/null 2>&1; then say "$what"; return; fi
    sleep 1
  done
  say "NOT within $most seconds: $what"
  return 1
}

# saving_goes_on <seconds>: saves something again and again and says how long it took at most
saving_goes_on() {
  local end=$((SECONDS + $1)) longest=0 start
  while [ "$SECONDS" -lt "$end" ]; do
    start=$(date +%s%N)
    timeout 600 "$root/systems/psql.sh" "$system" 'create table can_save (); drop table can_save' >/dev/null 2>&1 || true
    start=$((($(date +%s%N) - start) / 1000000))
    if [ "$start" -gt "$longest" ]; then longest=$start; fi
    sleep 1
  done
  say "In the next $1 seconds saving something took $longest ms at most"
}
