#!/usr/bin/env bash
# Brings the data back from the backup. Two steps, because somebody should look in between.
#
#   restore.sh <system> make <time> <Git repository> <branch>
#       Makes a new database beside the old one, with everything as it was at that time. The website does not notice.
#       <time> is like "2027-01-03 10:41:00+00", or "newest" for the last change that has reached the backup store.
#
#   restore.sh <system> use <Git repository> <branch>
#       The website goes over to the new database, and the old one is deleted. Its backups stay.
#
# Both only change Git, like every other change to a system.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
system=$1 step=$2
shift 2
export KUBECONFIG=$here/$system.kubeconfig
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
take() {
  git clone -q --depth 5 --branch "$2" "$1" "$work"
  cd "$work/website/$system"
  git config user.name "${GIT_NAME:-$(git log -1 --format=%an)}"
  git config user.email "${GIT_EMAIL:-$(git log -1 --format=%ae)}"
}
save() {
  git add -A .
  git diff --cached --quiet >/dev/null || git commit -qm "$1"
  git push -q origin HEAD
  # Argo CD looks every 30 seconds by itself. Here every second counts.
  kubectl -n argocd annotate application website argocd.argoproj.io/refresh=normal --overwrite >/dev/null
}
number() { awk -F'"' -v name="  $1:" 'index($0, name) == 1 {print $2}' versions.yaml; }
next() { tr a-y b-z <<<"${1: -1}"; }
count() { DATABASE=$1 "$here/psql.sh" "$system" "$looks" 2>/dev/null | tr '\n' ' ' || echo "no answer"; }
looks="select t || ' ' || (xpath('/row/c/text()', query_to_xml('select count(*) as c from ' || t, false, true, '')))[1]
       from unnest(array['customer', 'job', 'booking', 'quote', 'invoice', 'payment']) t where to_regclass(t) is not null"

# One question for each table: which rows were written after that time? Who is signed in does not matter here.
changed_after="select format('select %L || count(*) || chr(10) || string_agg(''    '' || left(row, 110), chr(10)) from (select t::text as row from %I t
         where pg_xact_commit_timestamp(t.xmin) > ''@time@'' limit 200) late having count(*) > 0;', '  ' || tablename || ': ', tablename)
       from pg_tables where schemaname = 'public' and tablename not in ('session', 'sign_in_try') order by tablename"

case $step in
  make)
    time=$1
    take "$2" "$3"
    old=$(number database) letter=$(next "$(number database)")
    new=database-$letter
    # What is still only in the old database goes to the backup store now, if the old database still answers.
    "$here/psql.sh" "$system" 'select pg_switch_wal()' >/dev/null 2>&1 || echo "$old does not answer. Everything up to its last sign of life is in the backup store."
    target="recoveryTarget: {targetTime: \"$time\"}"
    [ "$time" = newest ] && target="# to the last change that has reached the backup store"
    mkdir "$new"
    cat >"$new/kustomization.yaml" <<YAML
# Brought back from the backup of $old, as it was at this time: $time
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - ../../database
nameSuffix: -$letter
patches:
  - target: {kind: Cluster}
    patch: |-
      - op: replace
        path: /spec/bootstrap
        value:
          recovery:
            source: before
            database: field_service
            owner: fsp_admin
            secret: {name: database-owner}
            $target
      - op: add
        path: /spec/externalClusters
        value:
          - name: before
            plugin:
              name: barman-cloud.cloudnative-pg.io
              parameters: {barmanObjectName: backup-store, serverName: $old}
YAML
    sed -i "s/^  - $old\$/&\n  - $new/" kustomization.yaml
    save "Bring back $old as $new, time: $time"
    start=$SECONDS last=""
    until [ "$last" = "Cluster in healthy state" ]; do
      state=$(kubectl -n website get cluster "$new" -o jsonpath='{.status.phase}' 2>/dev/null || true)
      if [ "$state" != "$last" ]; then printf '%4ss  %s\n' "$((SECONDS - start))" "${state:-waiting for Argo CD}"; last=$state; fi
      if [[ $state == *unrecoverable* ]]; then
        echo "This backup cannot be used: it is damaged or not complete. $new is taken out again, $old was not touched."
        git revert --no-edit HEAD >/dev/null
        save "Take out $new, its backup cannot be used"
        exit 1
      fi
      if [ $((SECONDS - start)) -gt "${PATIENCE:-1200}" ]; then echo "$new is not ready."; exit 1; fi
      sleep 1
    done
    if [ "$time" != newest ]; then
      echo "Saved or changed after $time, and not in $new. Somebody has to enter this again:"
      late=$(DATABASE=$old "$here/psql.sh" "$system" "$changed_after" 2>/dev/null | sed "s/@time@/$time/" | DATABASE=$old "$here/psql.sh" "$system" 2>/dev/null || true)
      echo "${late:-  nothing}"
    fi
    echo "$old: $(count "$old")"
    echo "$new: $(count "$new")"
    echo "If this is what you expect:  systems/restore.sh $system use $2 $3"
    ;;
  use)
    take "$1" "$2"
    old=$(number database) new=database-$(next "$(number database)")
    [ -d "$new" ] || { echo "There is no $new yet. First: restore.sh $system make ..."; exit 1; }
    sed -i "s/^  database: .*/  database: \"$new\"/" versions.yaml
    sed -i "/^  - $old\$/d" kustomization.yaml
    git rm -rq "$old"
    save "The $system system uses $new"
    start=$SECONDS
    until [ "$(kubectl -n website get service database -o json | jq -r '.spec.selector["cnpg.io/cluster"]')" = "$new" ] &&
      ! kubectl -n website get cluster "$old" >/dev/null 2>&1; do sleep 1; done
    echo "The website uses $new since $((SECONDS - start)) s after the change in Git. $old is deleted, its backups stay."
    ;;
  *) echo "make or use"; exit 1 ;;
esac
