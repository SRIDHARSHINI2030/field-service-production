#!/usr/bin/env bash
# Drill 6: somebody deletes the table with all bookings. This script does what docs/drill-deleted-table.md lets a person do.
#   6_table.sh live <Git repository> <branch the system follows>
# shellcheck source=SCRIPTDIR/common.sh
source "$(dirname "$0")/common.sh"
repository=$2 branch=$3
before=$(psql "select count(*) from booking")
now_it_happens "The table with $before bookings is deleted"
# Somebody may be booking at this very moment. Then the database refuses, and it is tried again.
until psql "drop table if exists booking cascade" >/dev/null 2>&1; do sleep 0.2; done
phone_rings RequestsFail 180
database=$(site get configmap versions -o jsonpath='{.data.database}')
line=$(site logs "$(site get cluster "$database" -o jsonpath='{.status.currentPrimary}')" -c postgres --since=10m |
  jq -rc 'select(.record.message? // "" | test("^statement: drop table (if exists )?booking"; "i")) | "\(.record.log_time) \(.record.user_name) \(.record.message)"' | tail -1)
say "In the log of the database: $line"
time=$(date -u -d "$(cut -d' ' -f1,2 <<<"$line") UTC - 1 second" '+%Y-%m-%d %H:%M:%S+00')
say "Everything goes back to $time"
"$root/systems/restore.sh" "$system" make "$time" "$repository" "$branch"
say "The copy is ready"
"$root/systems/restore.sh" "$system" use "$repository" "$branch"
until_true "The board works again" 300 "$root/measure/works.sh" "$system"
say "Bookings before: $before, now: $(psql "select count(*) from booking")"
say "Calls: $(calls | paste -sd ';' || true)"
