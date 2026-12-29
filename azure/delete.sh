#!/usr/bin/env bash
# Deletes everything of this project on Azure, and looks afterwards whether something is left.
#
#   delete.sh        only shows what would be deleted
#   delete.sh yes    deletes it, for good, with the database and its backups
set -euo pipefail
cd "$(dirname "$0")"
if ./left_running.sh; then exit 0; fi
if [ "${1:-}" != yes ]; then
  echo "Nothing was deleted. To delete all of this for good: delete.sh yes"
  exit 0
fi
# The group of the machines (MC_...) belongs to the cluster and goes with it.
for name in $(az group list --query "[?starts_with(name, 'field-service-')].name" --output tsv); do
  az group delete --name "$name" --yes --no-wait
done
end=$((SECONDS + ${PATIENCE:-3600}))
until ./left_running.sh; do
  if [ "$SECONDS" -gt "$end" ]; then echo "Look at https://portal.azure.com, something does not go away."; exit 1; fi
  sleep "${PAUSE:-30}"
done
