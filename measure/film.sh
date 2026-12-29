#!/usr/bin/env bash
# Films the board of a dispatcher and the dashboard while something happens. Two films with one picture for each look, and
# beside them the time of each picture.  film.sh <system> <website's code> <folder> <command...>    ends like the command
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
system=$1 code=$(cd "$2" && pwd) folder=$3
shift 3
mkdir -p "$folder"
port=3940
website=$(terraform -chdir="$here/../systems" output -raw address)
kubectl --kubeconfig "$here/../systems/$system.kubeconfig" -n dashboard port-forward deploy/grafana "$port:3000" >/dev/null &
forward=$!
trap 'kill "$forward" 2>/dev/null || true' EXIT
for _ in $(seq 20); do curl -sf "http://localhost:$port/api/health" >/dev/null && break; sleep 1; done
work=$(mktemp -d)
node "$here/film.mjs" "$code" "$website" "http://localhost:$port/d/website/x?kiosk&from=now-5m&to=now&refresh=5s&timezone=utc" "$work" &
film=$!
sleep 20
printf '{"begins": %s}\n' "$(date +%s%3N)" >"$folder/film.json"
ended=0
"$@" || ended=$?
printf '{"ends": %s}\n' "$(date +%s%3N)" >>"$folder/film.json"
sleep 20
kill -TERM "$film" && wait "$film" || true
for kind in board dashboard; do
  ffmpeg -y -loglevel error -framerate 10 -i "$work/$kind/%05d.jpg" -vf 'scale=trunc(iw/2)*2:trunc(ih/2)*2' -c:v libx264 -crf 20 -pix_fmt yuv420p "$folder/$kind.mp4"
  cp "$work/$kind.jsonl" "$folder/"
done
exit "$ended"
