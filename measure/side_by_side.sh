#!/usr/bin/env bash
# Can the version that is running live with the tables of the next one? Asked before each release, because during the
# release both are in use, and because the next one may be taken back when its tables are already there.
#
#   side_by_side.sh <version before> <new version> <version of the made-up data> <folder with playwright>
#
# Everything happens in containers that are thrown away: a database with data, the tables of the new version, and then
# both versions on it, with people in real browsers. Ends with 1 if anything goes wrong for them.
set -euo pipefail
before=$1 new=$2 data=$3 browsers=$(cd "$4" && pwd)
store=${STORE:-ghcr.io/sridharshini2030}
cd "$(dirname "$0")"
net=side-by-side
DEMO_PASSWORD=$(openssl rand -hex 12) key=$(openssl rand -hex 12)
export DEMO_PASSWORD
admin=postgres://fsp_admin:$key@$net-database/fsp
web=postgres://fsp_web:$key@$net-database/fsp
clean() {
  docker rm -f $net-database $net-before $net-new >/dev/null 2>&1 || true
  docker network rm $net >/dev/null 2>&1 || true
}
trap clean EXIT
clean
docker network create $net >/dev/null
tables() { docker run --rm --network $net -e DATABASE_ADMIN_URL="$admin" -e DATABASE_URL="$web" "$store/field-service-website:$1" node scripts/migrate.ts; }

docker run -d --name $net-database --network $net -e POSTGRES_USER=fsp_admin -e POSTGRES_PASSWORD="$key" -e POSTGRES_DB=fsp \
  "${DATABASE_IMAGE:-postgres:18.7-alpine}" >/dev/null
until docker exec $net-database pg_isready -q -h 127.0.0.1 -U fsp_admin -d fsp; do sleep 1; done
echo "Tables of $before:"; tables "$before"
docker run --rm --network $net -e DATABASE_ADMIN_URL="$admin" -e DEMO_PASSWORD "$store/field-service-made-up-work:$data" python generate.py --jobs 20000 >/dev/null
echo "Tables of $new:"; tables "$new"

port=4101
bad=0
for version in "$before" "$new"; do
  name=$net-$([ "$version" = "$before" ] && echo before || echo new)
  docker run -d --name "$name" --network $net -p 127.0.0.1:$port:3000 -e DATABASE_URL="$web" -e SECURE_COOKIE=no -e PROXIES=0 \
    -e STRIPE_ADDRESS=http://127.0.0.1:4242 -e STRIPE_KEY=sk_test_stand_in "$store/field-service-website:$version" >/dev/null
  until curl -sf -o /dev/null http://127.0.0.1:$port/api/ready; do sleep 1; done
  VISITORS=${VISITORS:-2} node browsers.mjs "$browsers" http://127.0.0.1:$port "${MINUTES:-0.5}" "/tmp/$name.json" >/dev/null
  echo "$version on the tables of $new: $(jq -c '{rounds, "rounds that went wrong": ."rounds that went wrong", "numbers written down": ."numbers written down", "numbers lost": ."numbers lost", "what went wrong": ."what went wrong"}' "/tmp/$name.json")"
  jq -e '.rounds > 0 and ."rounds that went wrong" == 0' "/tmp/$name.json" >/dev/null || bad=1
  port=$((port + 1))
done
if [ $bad = 1 ]; then echo "$new must not follow $before."; exit 1; fi
echo "$new may follow $before."
