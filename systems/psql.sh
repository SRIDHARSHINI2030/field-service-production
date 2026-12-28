#!/usr/bin/env bash
# Runs SQL in the main database of a system, as its administrator.
#
#   psql.sh live 'select count(*) from job'      or   psql.sh live < file.sql
#   DATABASE=database-b psql.sh live ...         asks another database than the one that the website uses
set -euo pipefail
KUBECONFIG="$(cd "$(dirname "$0")" && pwd)/$1.kubeconfig"
export KUBECONFIG
database=${DATABASE:-$(kubectl -n website get configmap versions -o jsonpath='{.data.database}')}
main=$(kubectl -n website get cluster "$database" -o jsonpath='{.status.currentPrimary}')
if [ $# -gt 1 ]; then
  exec kubectl -n website exec "$main" -c postgres -- psql -v ON_ERROR_STOP=1 -Atq field_service -c "$2"
fi
exec kubectl -n website exec -i "$main" -c postgres -- psql -v ON_ERROR_STOP=1 -Atq field_service
