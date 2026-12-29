#!/usr/bin/env bash
# Tries delete.sh and left_running.sh against a stand-in for the program "az", because there was no account to try them with.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat >"$work/az" <<'AZ'
#!/usr/bin/env bash
# Knows two groups until they are deleted. The deletion takes two more questions.
state=$(dirname "$0")/state
case "$1 $2" in
  "group list")
    if [ -e "$state" ]; then left=$(($(cat "$state") - 1)); echo "$left" >"$state"; if [ "$left" -le 0 ]; then exit 0; fi; fi
    if [[ $* == *provisioningState* ]]; then printf 'field-service-live\teastus2\tSucceeded\nMC_field-service-live\teastus2\tSucceeded\n'; else echo field-service-live; fi
    ;;
  "resource list") echo 7 ;;
  "group delete") [[ $* == *"--name field-service-live --yes"* ]] || exit 1; echo "$4" >>"$(dirname "$0")/deleted"; echo 3 >"$state" ;;
  *) echo "The stand-in does not know: $*" >&2; exit 1 ;;
esac
AZ
chmod +x "$work/az"
export PATH=$work:$PATH PAUSE=0 PATIENCE=5

if ./left_running.sh >"$work/out"; then echo "left_running.sh has not seen the two groups"; exit 1; fi
grep -q "field-service-live in eastus2 (Succeeded), 7 parts" "$work/out"
./delete.sh >"$work/out"
[ ! -e "$work/deleted" ] || { echo "delete.sh deletes without being told"; exit 1; }
./delete.sh yes >"$work/out"
[ "$(cat "$work/deleted")" = field-service-live ]
[[ $(tail -1 "$work/out") == *"Nothing of this project"* ]]
echo "The commands for Azure do what they should, against a stand-in."
