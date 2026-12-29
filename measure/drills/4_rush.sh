#!/usr/bin/env bash
# Drill 4: within a minute 710 people are at work instead of 71, for four minutes.   4_rush.sh live <website's code>
# shellcheck source=SCRIPTDIR/common.sh
source "$(dirname "$0")/common.sh"
code=$(cd "$2" && pwd)
results=${RESULTS:-$(mktemp -d)}
address=$(terraform -chdir="$root/systems" output -raw address)
copies() { site get rollout website -o jsonpath='{.status.readyReplicas}'; }
# speed: how long 95 of 100 requests have taken in the last 30 seconds, in ms, as the gateway has measured it
speed() {
  kubectl -n monitoring exec prometheus-monitoring-prometheus-0 -c prometheus -- promtool query instant -o json http://localhost:9090 \
    'histogram_quantile(0.95, sum by (le) (rate(envoy_cluster_upstream_rq_time_bucket{envoy_cluster_name=~"service/website/website/.*"}[30s])))' |
    jq -r '.[0].value[1] | tonumber | round'
}
# How much of a core each copy uses, as the program sees it that adds copies. From 300m on it adds one.
use() { site get hpa website -o jsonpath='{.status.currentMetrics[0].containerResource.current.averageValue}'; }
# How busy the whole computer was in the last ten seconds, in percent.
ticks() { awk '/^cpu / {print $2 + $3 + $4 + $7 + $8 + $9, $2 + $3 + $4 + $5 + $6 + $7 + $8 + $9}' /proc/stat; }
busy() {
  local before after
  before=$(ticks)
  sleep 10
  after=$(ticks)
  awk '{printf "%.0f", 100 * ($3 - $1) / ($4 - $2)}' <<<"$before $after"
}
usual() { [ "$(speed)" -le $((normal * 3 / 2 + 20)) ]; }

sleep 30
normal=$(speed)
now_it_happens "639 more people begin. Copies of the website: $(copies). 95 of 100 requests take up to $normal ms"
DISPATCHERS=90 TECHNICIANS=549 AFFECTED="$results/rush.json" PYTHONPATH="$code/load" locust -f "$root/measure/rush.py,$root/measure/affected.py" \
  --headless --host "$address" -u 639 -r 11 -t 5m --only-summary >"$results/rush.txt" 2>&1 &
for _ in $(seq 30); do
  machine=$(busy)
  say "$(copies) copies, 95 of 100 requests up to $(speed) ms, each copy uses $(use) of a core, the computer is $machine % busy"
done
wait
say "The rush is over. $(jq -r '"\(.failed) of \(.requests) requests of the 639 failed, \(.["slower than a second"]) took longer than a second"' "$results/rush.json")"
until_true "As fast as before again" 300 usual
say "Calls: $(calls | paste -sd ';' || true)"
