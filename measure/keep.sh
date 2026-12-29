#!/usr/bin/env bash
# Keeps a folder with results in the branch "results", so that every number can be traced to its run.  keep.sh <folder>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
folder=$1
name="$(date -u +%Y-%m-%d)_$(tr "[:upper:] " "[:lower:]_" <<<"$GITHUB_WORKFLOW")_$GITHUB_RUN_NUMBER"
work=$(mktemp -d)
address="https://x-access-token:$GITHUB_TOKEN@github.com/$GITHUB_REPOSITORY.git"
if ! git clone -q --depth 1 --branch results "$address" "$work" 2>/dev/null; then
  git init -q -b results "$work"
  git -C "$work" remote add origin "$address"
fi
mkdir -p "$work/$name"
cp -R "$folder"/. "$work/$name/"
# Without the colours of the terminal.
find "$work/$name" -name "*.txt" -exec sed -i 's/\x1b\[[0-9;]*m//g' {} +
# The key of this run ends with the run, but it has no business in a file that everybody can read.
grep -rlF "$GITHUB_TOKEN" "$work/$name" | while read -r file; do sed -i "s|$GITHUB_TOKEN|***|g" "$file"; done || true
# Whatever else looks like a password or key stays out, and then this step fails, so that somebody looks.
found=0
"$here/tools.sh" "$work.tools" gitleaks
"$work.tools/gitleaks" dir --no-banner --redact --config "$here/../.gitleaks.toml" --report-format json --report-path "$work.found" "$work/$name" || found=1
jq -r '.[].File' "$work.found" | sort -u | while read -r file; do
  echo "Left out, something in it looks like a password or key." >"$file"
  echo "Left out: ${file#"$work/"}"
done
cd "$work"
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add -A
git commit -qm "Results of $GITHUB_WORKFLOW $GITHUB_RUN_NUMBER, version ${GITHUB_SHA:0:7}"
# Several runs may end at the same moment.
for _ in 1 2 3 4 5 6 7 8; do
  if git push -q origin results; then exit $found; fi
  sleep $((RANDOM % 10 + 3))
  git pull -q --rebase origin results
done
exit 1
