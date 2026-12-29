#!/usr/bin/env bash
# Does something to a system while people work in it, and writes down who noticed.
#
#   under_load.sh <system> <folder with the website's code> <folder for the results> <command...>
#
# 71 people of the load test (PEOPLE changes that) and some with real browsers (VISITORS). They start before the command, and
# go on for half a minute after it. Ends the way the command ended.
set -euo pipefail
system=$1 code=$(cd "$2" && pwd) results=$3
shift 3
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$results"
results=$(cd "$results" && pwd)
address=$(terraform -chdir="$here/../systems" output -raw address)
DEMO_PASSWORD=$(kubectl --kubeconfig "$here/../systems/$system.kubeconfig" -n website get secret made-up-work -o jsonpath='{.data.DEMO_PASSWORD}' | base64 -d)
export DEMO_PASSWORD
people=${PEOPLE:-71}

AFFECTED="$results/people.json" locust -f "$code/load/locustfile.py,$here/affected.py" --headless --host "$address" -u "$people" -r 1 \
  --reset-stats --only-summary >"$results/load.txt" 2>&1 &
load=$!
VISITORS=${VISITORS:-3} node "$here/browsers.mjs" "$code" "$address" 300 "$results/browsers.json" >/dev/null 2>"$results/browsers_errors.txt" &
browsers=$!
trap 'kill "$load" "$browsers" 2>/dev/null || true' EXIT
sleep $((people + 9))

start=$(date +%s)
ended=0
"$@" 2>&1 | tee "$results/what_happened.txt" || ended=$?
seconds=$(($(date +%s) - start))
sleep 30

kill -TERM "$load" "$browsers" || true
wait "$load" "$browsers" || true
trap - EXIT
jq -n --arg command "$*" --argjson seconds "$seconds" --argjson ended "$ended" --slurpfile people "$results/people.json" --slurpfile browsers "$results/browsers.json" \
  '{command: $command, "ended with": $ended, seconds: $seconds, people: $people[0], browsers: $browsers[0]}' >"$results/summary.json"
jq -r '"Load test: \(.people.failed) of \(.people.requests) requests failed. Browsers: \(.browsers["rounds that went wrong"]) of \(.browsers.rounds) visits went wrong, \(.browsers["numbers lost"]) of \(.browsers["numbers written down"]) numbers lost at once, \(.browsers["saved numbers missing at the end"]) of \(.browsers["customers looked at again at the end"]) missing at the end, \(.browsers["saved although the answer was an error"]) saved although the answer was an error."' "$results/summary.json"
"$here/picture.sh" "$system" "$code" "$results/dashboard.png" $((start - 90)) || echo "No picture of the dashboard."
exit "$ended"
