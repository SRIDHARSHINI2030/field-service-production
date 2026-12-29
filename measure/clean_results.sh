#!/usr/bin/env bash
# Takes private keys out of the whole history of the branch "results". Needed once: until 29 December Terraform printed the key
# of each cluster into the log when it deleted it. The clusters were gone by then, but a key has no place there.
set -euo pipefail
work=$(mktemp -d)
address="https://x-access-token:$GITHUB_TOKEN@github.com/$GITHUB_REPOSITORY.git"
git clone -q --branch results --single-branch "$address" "$work"
quiet="$(cd "$(dirname "$0")/../systems" && pwd)/quiet.sh"
cd "$work"
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
FILTER_BRANCH_SQUELCH_WARNING=1 git filter-branch --tree-filter "
  grep -rlE 'BEGIN [A-Z ]*PRIVATE KEY|client-key-data: LS0' . | while read -r file; do '$quiet' <\"\$file\" >$work.clean && cp $work.clean \"\$file\"; done || true" results
if grep -rlE 'BEGIN [A-Z ]*PRIVATE KEY|client-key-data: LS0' . --exclude-dir=.git; then exit 1; fi
git push -q --force-with-lease=results:origin/results origin results
git log --oneline
