#!/usr/bin/env bash
# Every part of a system tries what it must not be able to do. Ends with 1 if anything succeeds.  rights.sh live
set -uo pipefail
system=$1
systems=$(cd "$(dirname "$0")/../systems" && pwd)
export KUBECONFIG=$systems/$system.kubeconfig
succeeded=0 tried=0

# refused <who and what> <command...>: the command has to fail, and the reason is shown
refused() {
  local answer
  tried=$((tried + 1))
  if answer=$(timeout 20 "${@:2}" 2>&1 </dev/null); then
    echo "SUCCEEDED  $1"
    succeeded=$((succeeded + 1))
  else
    printf 'refused    %-72s %s\n' "$1" "$(grep -v '^\s*$\|Defaulted\|command terminated' <<<"$answer" | tail -1 | cut -c1-110)"
  fi
}
works() { if timeout 20 "${@:2}" >/dev/null 2>&1 </dev/null; then echo "works      $1"; else echo "DOES NOT WORK  $1"; succeeded=$((succeeded + 1)); fi; }
may_not() { refused "$1" kubectl auth can-i --as "$2" "${@:3}"; }

release=$systems/$system.release.kubeconfig
if [ -f "$release" ]; then
  as_release() { kubectl --kubeconfig "$release" "$@"; }
  export -f as_release; export release
  works "release run of GitHub: look at a release" kubectl --kubeconfig "$release" -n website get rollout website
  refused "release run of GitHub: read the secrets of the website" kubectl --kubeconfig "$release" -n website get secrets
  refused "release run of GitHub: change the release directly" kubectl --kubeconfig "$release" -n website patch rollout website --type merge -p '{"spec":{"paused":true}}'
  refused "release run of GitHub: delete a copy of the website" kubectl --kubeconfig "$release" -n website delete pod -l app=website
  refused "release run of GitHub: open a shell in the database" kubectl --kubeconfig "$release" -n website exec database-a-1 -- true
fi

pod=$(kubectl -n website get pods -l app=website -o jsonpath='{.items[0].metadata.name}')
in_website() { echo "kubectl -n website exec $pod -c website --"; }
ask() { echo "const s = require('net').connect({host: '$1', port: $2, timeout: 5000}); s.on('connect', () => process.exit(0)).on('error', (e) => { console.error(e.code); process.exit(1); }).on('timeout', () => { console.error('no answer'); process.exit(1); })"; }
# shellcheck disable=SC2046
{
  works "website: reach its database" $(in_website) node -e "$(ask database 5432)"
  refused "website: reach the backup store" $(in_website) node -e "$(ask store.backup-store 8333)"
  refused "website: reach Kubernetes" $(in_website) node -e "$(ask kubernetes.default 443)"
  refused "website: reach the internet" $(in_website) node -e "$(ask 1.1.1.1 443)"
  refused "website: reach the monitoring" $(in_website) node -e "$(ask monitoring-prometheus.monitoring 9090)"
  refused "website: write to its own disk" $(in_website) node -e "require('fs').writeFileSync('/app/server.js', '')"
  refused "website: be administrator in its container" $(in_website) node -e "if (process.getuid() !== 0) { console.error('it is user ' + process.getuid()); process.exit(1); }"
  # The address of the database stands in the container, because the website needs it.
  refused "website's account in the database: read jobs without a person signed in" $(in_website) node -e \
    "const pg = require('pg'); const c = new pg.Client(process.env.DATABASE_URL); c.connect().then(() => c.query('select * from job limit 1')).then(() => process.exit(0), (e) => { console.error(e.message); process.exit(1); })"
  refused "website's account in the database: change a table" $(in_website) node -e \
    "const pg = require('pg'); const c = new pg.Client(process.env.DATABASE_URL); c.connect().then(() => c.query('alter table job add column x text')).then(() => process.exit(0), (e) => { console.error(e.message); process.exit(1); })"
}

may_not "Argo CD: change its own rights (its own role)" system:serviceaccount:argocd:argocd-server update clusterroles
refused "Argo CD: give itself all rights" kubectl --as system:serviceaccount:argocd:argocd-application-controller create clusterrolebinding argocd-more --clusterrole cluster-admin --serviceaccount argocd:argocd-server
may_not "job that makes secrets: read one" system:serviceaccount:website:make-secrets get secrets -n website
may_not "job that makes secrets: write one somewhere else" system:serviceaccount:website:make-secrets create secrets -n argocd
may_not "job of the backup store: read the secrets of the website" system:serviceaccount:backup-store:make-keys get secrets -n website
may_not "monitoring: read secrets" system:serviceaccount:monitoring:monitoring-prometheus get secrets -n website
may_not "monitoring: open a shell anywhere" system:serviceaccount:monitoring:monitoring-prometheus create pods/exec -n website

# The key with which the website's database writes its backups.
database=$(kubectl -n website get configmap versions -o jsonpath='{.data.database}')
main=$(kubectl -n website get cluster "$database" -o jsonpath='{.status.currentPrimary}')
key() { kubectl -n website get secret backup-store -o jsonpath="{.data.$1}" | base64 -d; }
with_key() {
  kubectl -n website exec "$main" -c plugin-barman-cloud -- env HOME=/tmp A="$(key accessKey)" S="$(key secretKey)" python3 -c "
import os, boto3
from botocore.config import Config
s = boto3.client('s3', endpoint_url='http://store.backup-store:8333', region_name='us-east-1', aws_access_key_id=os.environ['A'], aws_secret_access_key=os.environ['S'], config=Config(s3={'addressing_style': 'path'}))
$1"
}
export -f with_key key; export main
works "key of the backups: see what is there" bash -c 'with_key "assert s.list_object_versions(Bucket=\"backups\", MaxKeys=1)[\"Versions\"]"'
refused "key of the backups: destroy a backup" bash -c 'with_key "v = s.list_object_versions(Bucket=\"backups\", MaxKeys=1)[\"Versions\"][0]; s.delete_object(Bucket=\"backups\", Key=v[\"Key\"], VersionId=v[\"VersionId\"])"'
refused "key of the backups: end the lock" bash -c 'with_key "s.put_object_lock_configuration(Bucket=\"backups\", ObjectLockConfiguration={\"ObjectLockEnabled\": \"Enabled\"})"'

echo "$tried tried, $succeeded succeeded that must not"
[ "$succeeded" = 0 ]
