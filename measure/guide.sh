#!/usr/bin/env bash
# Does what docs/drill-deleted-table.md asks of a person: the commands come out of that file, and it runs in the same kind of
# computer as a codespace. So the written steps are known to work before somebody stands in front of them.
#   guide.sh <branch to use instead of "drill">
set -euo pipefail
branch=$1
guide=docs/drill-deleted-table.md
steps=$(grep -c '^```' "$guide")
[ "$steps" = 20 ] || { echo "The guide has $((steps / 2)) commands and not 10. This script has to be changed too."; exit 1; }
begin=$SECONDS
say() { printf '\n%5ss  %s\n' "$((SECONDS - begin))" "$*"; }
commands() { awk -v n="$1" '/^```/ {inside = !inside; i += inside; next} inside && i == n' "$guide" | sed "s/\bdrill\b/$branch/g"; }
do_it() {
  local text
  text=$(commands "$1")
  echo "        \$ ${text//$'\n'/$'\n        $ '}"
  eval "$text"
}

say "1. Get ready"
do_it 1
do_it 2
password=$(eval "$(commands 3)")
export KUBECONFIG=$PWD/systems/live.kubeconfig
cookies=$(mktemp)
board() { curl -s -o /dev/null -w '%{http_code}' -b "$cookies" http://localhost:8080/board; }
sign_in() {
  curl -sf -o /dev/null -c "$cookies" -H 'Origin: http://localhost:8080' -H 'Content-Type: application/json' \
    -d "{\"email\":\"dispatcher1.louisville@example.com\",\"password\":\"$password\"}" http://localhost:8080/api/sign-in
}
sign_in
say "Signed in. The board answers with $(board)"

say "2. Before it happens"
do_it 4
before=$(systems/psql.sh live 'select count(*) from booking')

say "3. It happens"
do_it 5
for _ in 1 2 3 4 5 6; do echo "        The board answers with $(board)"; sleep 10; done

say "4. The phone rings"
call=""
for _ in $(seq 60); do
  call=$(eval "$(commands 6)" || true)
  [ -z "$call" ] || break
  sleep 5
done
echo "${call:-Nobody was called.}"
[ -n "$call" ]

say "5. What was it, and when?"
log=$(do_it 7)
echo "$log"
line=$(grep -i 'drop table booking' <<<"$log" | grep -v '^ *\$' | tail -1)
time=$(date -u -d "$(cut -d' ' -f1,2 <<<"$line") UTC - 1 second" '+%Y-%m-%d %H:%M:%S+00')

say "6. Bring it back, to $time"
make=$(commands 8 | sed -E "s/\"[0-9: +-]+\"/\"$time\"/")
grep -qF "$time" <<<"$make"
echo "        \$ $make"
eval "$make"
do_it 9
# Whoever signed in just before the table was deleted has to do it again, as in the guide.
for _ in $(seq 300); do
  if sign_in && [ "$(board)" = 200 ]; then break; fi
  sleep 1
done
[ "$(board)" = 200 ]
after=$(systems/psql.sh live 'select count(*) from booking')
say "The board works again. Bookings before: $before, now: $after"
[ "$before" = "$after" ]

say "7. Clean up"
do_it 10
say "Every step of the guide works"
