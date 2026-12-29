#!/usr/bin/env bash
# Drill 3: somebody brings far too much data into the database, until its disk is full. Nobody does anything until then.
# shellcheck source=SCRIPTDIR/common.sh
source "$(dirname "$0")/common.sh"
database=$(site get configmap versions -o jsonpath='{.data.database}')
machine_of() { site get pod "$1" -o jsonpath='{.spec.nodeName}'; }
main() { site get cluster "$database" -o jsonpath='{.status.currentPrimary}'; }
free() { docker exec "$(machine_of "$(main)")" df -m --output=avail /var/local-path-provisioner | tail -1 | tr -d ' '; }
can_save() { psql 'create table can_save (); drop table can_save'; }
whole() { [ "$(site get cluster "$database" -o json | jq -r '"\(.status.phase) \(.status.readyInstances)"')" = "Cluster in healthy state 2" ]; }

if ! docker exec "$(machine_of "$(main)")" test -e /var/local-path-provisioner/reserve; then
  echo "This system has no small disks (systems/disks.sh). The drill would fill the disk of this computer."
  exit 1
fi
before=$(psql "select count(*) from booking")
psql "create table import (text text)"
now_it_happens "The import begins. Free on the disk of the main database: $(free) MB"
phone_rings DiskFillsUp 300 &
rows=0
while reason=$(psql "insert into import select repeat(md5(random()::text), 32) from generate_series(1, 25000)" 2>&1); do rows=$((rows + 25)); sleep 0.5; done
say "The import stops after $rows thousand rows, $(free) MB are free. $(head -1 <<<"$reason" | cut -c1-150)"
wait
if can_save >/dev/null 2>&1; then say "Small changes can still be saved"; else say "Nothing can be saved any more: $(can_save 2>&1 | head -1 | cut -c1-120)"; fi
sleep 20
say "The database: $(site get cluster "$database" -o jsonpath='{.status.phase}')"

say "The reserve on both disks is deleted"
for pod in $(site get pods -l "cnpg.io/cluster=$database,cnpg.io/podRole=instance" -o jsonpath='{.items[*].metadata.name}'); do
  docker exec "$(machine_of "$pod")" rm -f /var/local-path-provisioner/reserve
done
until_true "Work can be saved again" 600 can_save
until_true "The import is deleted" 60 psql "drop table import"
until_true "Both copies of the database work" 600 whole
saving_goes_on 60
say "Free: $(free) MB. Bookings before: $before, now: $(psql "select count(*) from booking")"
say "Calls: $(calls | paste -sd ';' || true)"
