#!/usr/bin/env bash
# How a release is done today: stop the website, change the tables, start the new version. 71 people go on
# working meanwhile. A person would need longer, because here nobody has to type.
#
#   by_hand.sh <image of the website> <image with the data script> <folder with the load test> <folder for the results>
set -euo pipefail
website=$1 data=$2 load=$3 results=$4
DEMO_PASSWORD=$(openssl rand -hex 12)
export DEMO_PASSWORD
admin=postgres://fsp_admin:$(openssl rand -hex 12)@database:5432/field_service
web=postgres://fsp_web:$(openssl rand -hex 12)@database:5432/field_service
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$results"

clean() { docker rm -f by-hand-website database >/dev/null 2>&1 || true; docker network rm by-hand >/dev/null 2>&1 || true; }
trap clean EXIT
clean
docker network create by-hand >/dev/null

docker run -d --name database --network by-hand -e POSTGRES_PASSWORD="$(openssl rand -hex 12)" \
  -e POSTGRES_INITDB_ARGS="--encoding=UTF8 --locale=C" postgres:18.7-alpine >/dev/null
until docker exec database pg_isready -q -h 127.0.0.1; do sleep 0.5; done
password=${admin#*fsp_admin:}
docker exec -i database psql -qU postgres <<SQL
create role fsp_admin login createrole password '${password%%@*}';
create database field_service owner fsp_admin;
SQL

tables() { docker run --rm --network by-hand -e DATABASE_ADMIN_URL="$admin" -e DATABASE_URL="$web" "$website" node scripts/migrate.ts; }
start() {
  docker run -d --name by-hand-website --network by-hand -p 8090:3000 -e DATABASE_URL="$web" -e SECURE_COOKIE=no -e PROXIES=1 \
    -e STRIPE_ADDRESS=http://127.0.0.1:4242 -e STRIPE_KEY=sk_test_stand_in -e STRIPE_WEBHOOK_SECRET=none "$website" >/dev/null
}

tables | tail -1
docker run --rm --network by-hand -e DATABASE_ADMIN_URL="$admin" -e DEMO_PASSWORD "$data" | head -1
start
until curl -sf http://localhost:8090/api/ready >/dev/null; do sleep 0.2; done

python "$here/offline.py" http://localhost:8090/api/alive "$results/offline.json" &
asking=$!
locust -f "$load/locustfile.py" --headless --host http://localhost:8090 -u 71 -r 1 -t "${LENGTH:-4m}" --reset-stats --only-summary \
  --csv "$results/requests" >"$results/locust.txt" 2>&1 &
working=$!

sleep "${RELEASE_AFTER:-150}"
echo "$(date -u +%T) stopping the website"
docker stop by-hand-website >/dev/null && docker rm by-hand-website >/dev/null
echo "$(date -u +%T) changing the tables"
tables | tail -1
echo "$(date -u +%T) starting the new version"
start
echo "$(date -u +%T) done"

wait $working || true
kill $asking || true
wait $asking || true
tail -40 "$results/locust.txt"
cat "$results/offline.json"
