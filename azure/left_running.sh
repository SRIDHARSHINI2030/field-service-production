#!/usr/bin/env bash
# Is anything of this project still on Azure, and so on the bill? Ends with 1 if there is. A workflow asks every evening.
#
# It asks Azure and not Terraform, because what Terraform has forgotten costs just as much.
set -euo pipefail
groups=$(az group list --query "[?starts_with(name, 'field-service-') || starts_with(name, 'MC_field-service-')].[name, location, properties.provisioningState]" --output tsv)
if [ -z "$groups" ]; then
  echo "Nothing of this project is on Azure."
  exit 0
fi
echo "Still on Azure:"
while IFS=$'\t' read -r name place state; do
  echo "  $name in $place ($state), $(az resource list --resource-group "$name" --query 'length(@)' --output tsv) parts"
done <<<"$groups"
exit 1
