#!/usr/bin/env bash
# Five changes that are bad on purpose. Each one has to be stopped by the gate that is there for it, and the same gate has to
# let the good one through.  bad_changes.sh <website's code with node_modules> <image that is good and signed>
set -uo pipefail
code=$1 image=$2
gate="$(cd "$(dirname "$0")" && pwd)/gate.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
missed=0
# stopped <what> <command...>   and   through <what> <command...>
stopped() { if "${@:2}" >"$work/out" 2>&1; then echo "NOT STOPPED  $1"; missed=1; else echo "stopped      $1"; fi; }
through() { if "${@:2}" >"$work/out" 2>&1; then echo "let through  $1"; else echo "WRONGLY STOPPED  $1"; tail -5 "$work/out"; missed=1; fi; }

# 1. A mistake in the code: the dispatcher of one branch can see the customers of all branches.
(cd "$code" && sed -i.good "s/using (branch_id = any ((select app.branches_as('dispatcher'))::smallint\[\]))/using (true)/" db/003_row_rules.sql)
stopped "a mistake in the code (tests)" bash -c "cd '$code' && npx vitest run tests/rows.test.ts"
mv "$code/db/003_row_rules.sql.good" "$code/db/003_row_rules.sql"
through "the code without the mistake" bash -c "cd '$code' && npx vitest run tests/rows.test.ts"

# 2. A package with a known hole.
mkdir "$work/image"
printf 'FROM %s\nCOPY package.json /app/node_modules/minimist/package.json\n' "$image" >"$work/image/Dockerfile"
echo '{"name": "minimist", "version": "1.2.5"}' >"$work/image/package.json"
docker build -q -t with-a-hole "$work/image" >/dev/null
stopped "a package with a known hole (holes)" "$gate" holes with-a-hole
through "the image without it" "$gate" holes "$image"

# 3. A key in the code. It is made up here, so that it does not stand in this file.
git init -q "$work/repo"
printf 'const key = "AKIA%s";\n' "$(tr -dc A-Z2-7 </dev/urandom | head -c 16)" >"$work/repo/pay.ts"
git -C "$work/repo" add -A
git -C "$work/repo" -c user.name=test -c user.email=test@example.com commit -qm "Pay faster"
stopped "a key in the code (passwords)" "$gate" passwords "$work/repo"
through "our own history" "$gate" passwords "$(dirname "$gate")/.."

# 4. An unsafe setting: a container that may do everything on its machine.
mkdir "$work/settings"
kubectl kustomize "$(dirname "$gate")/../website/live" >"$work/settings/website.yaml"
cp "$(dirname "$gate")/../.trivyignore" "$work/settings/"
through "our own settings" bash -c "cd '$work/settings' && '$gate' settings ."
sed -i '0,/allowPrivilegeEscalation: false/s//privileged: true/' "$work/settings/website.yaml"
stopped "a container with all rights (settings)" bash -c "cd '$work/settings' && '$gate' settings ."

# 5. An image that our workflow has not built.
stopped "an image from somewhere else (signature)" "$gate" signature docker.io/library/node:24-alpine
through "our own image" "$gate" signature "$image"

exit $missed
