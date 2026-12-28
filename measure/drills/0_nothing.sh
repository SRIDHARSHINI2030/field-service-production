#!/usr/bin/env bash
# No drill: half an hour of normal work. Nobody may be called.
# shellcheck source=SCRIPTDIR/common.sh
source "$(dirname "$0")/common.sh"
now_it_happens "Nothing happens for ${MINUTES:-30} minutes"
sleep $((${MINUTES:-30} * 60))
false_calls=$(calls)
say "Calls: ${false_calls:-none}"
[ -z "$false_calls" ]
