#!/usr/bin/env bash
# Drill 5: the password of the database in the secret of the website is replaced by a wrong one.
# shellcheck source=SCRIPTDIR/common.sh
source "$(dirname "$0")/common.sh"
right=$(site get secret website -o jsonpath='{.data.DATABASE_URL}')
wrong=$(base64 -d <<<"$right" | sed 's/:[^:@]*@/:wrong@/' | base64 -w0)
write() { site patch secret website --type merge -p "{\"data\":{\"DATABASE_URL\":\"$1\"}}" >/dev/null; }
copies() { site get pods -l app=website -o json | jq -r '"\([.items[] | select(any(.status.conditions[]; .type == "Ready" and .status == "True"))] | length) of \(.items | length) copies are ready"'; }

now_it_happens "The password is wrong now"
write "$wrong"
phone_rings NewCopyCannotStart 180
site delete pod "$(site get pods -l app=website -o jsonpath='{.items[0].metadata.name}')" --wait=false >/dev/null
say "One copy is replaced, as after a release or a lost machine"
sleep 45
say "$(copies)"
write "$right"
say "The password is right again"
until_true "All copies are ready" 180 kubectl -n website wait pod -l app=website --for=condition=Ready --timeout=1s
say "Calls: $(calls | paste -sd ';' || true)"
