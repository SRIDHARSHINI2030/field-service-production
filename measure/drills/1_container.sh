#!/usr/bin/env bash
# Drill 1: one of the copies of the website is killed, without a warning and without time to finish anything.
# shellcheck source=SCRIPTDIR/common.sh
source "$(dirname "$0")/common.sh"
wanted=$(site get rollout website -o jsonpath='{.spec.replicas}')
all_ready() { [ "$(site get pods -l app=website -o json | jq '[.items[] | select(any(.status.conditions[]; .type == "Ready" and .status == "True"))] | length')" -ge "$wanted" ]; }
one_missing() { ! all_ready; }

pod=$(site get pods -l app=website -o jsonpath='{.items[0].metadata.name}')
machine=$(site get pod "$pod" -o jsonpath='{.spec.nodeName}')
container=$(site get pod "$pod" -o jsonpath='{.status.containerStatuses[0].containerID}')
number=$(docker exec "$machine" crictl inspect "${container#containerd://}" | jq .info.pid)
now_it_happens "$pod on $machine is killed"
docker exec "$machine" kill -9 "$number"
until_true "Kubernetes has noticed it" 30 one_missing || true
until_true "All $wanted copies work again" 120 all_ready
sleep 45
say "Calls: $(calls | paste -sd ';' || true)"
