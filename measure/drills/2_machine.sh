#!/usr/bin/env bash
# Drill 2: the machine with the main database is switched off, as if somebody had pulled the plug.
# shellcheck source=SCRIPTDIR/common.sh
source "$(dirname "$0")/common.sh"
database=$(site get configmap versions -o jsonpath='{.data.database}')
main() { site get cluster "$database" -o jsonpath='{.status.currentPrimary}'; }
old=$(main)
machine=$(site get pod "$old" -o jsonpath='{.spec.nodeName}')
another_main() { [ "$(main)" != "$old" ] && psql 'select 1'; }
can_save() { psql 'create temporary table can_save ()'; }
rest_ready() { site get pods -l app=website -o json | jq -e --arg machine "$machine" '[.items[] | select(.spec.nodeName != $machine and any(.status.conditions[]; .type == "Ready" and .status == "True"))] | length >= 3'; }
database_whole() { [ "$(site get cluster "$database" -o jsonpath='{.status.readyInstances}')" = 2 ]; }

before=$(psql "select count(*) from booking")
now_it_happens "$machine is switched off. On it: $(kubectl get pods -A --field-selector "spec.nodeName=$machine,status.phase=Running" --no-headers | awk '$1 != "kube-system" {print $2}' | paste -sd ' ')"
# Whatever comes out of this, the next drill needs the machine.
trap 'docker start "$machine" >/dev/null' EXIT
docker kill "$machine" >/dev/null
phone_rings DatabaseGone 180 &
until_true "The second database has taken over" 300 another_main
until_true "Work can be saved again" 60 can_save
until_true "Three copies of the website work on the other machines" 600 rest_ready
wait
say "Bookings before: $before, now: $(psql "select count(*) from booking")"
docker start "$machine" >/dev/null
say "$machine is switched on again"
until_true "The database has two copies again" 600 database_whole
saving_goes_on 60
say "Calls: $(calls | paste -sd ';' || true)"
