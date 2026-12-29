#!/usr/bin/env bash
# Runs a step and keeps what it says with the results as well. GitHub shows its own logs only for 90 days.  noted.sh <step>
mkdir -p "${RESULTS:-results}"
bash -e -o pipefail "$1" 2>&1 | tee -a "${RESULTS:-results}/log.txt"
exit "${PIPESTATUS[0]}"
