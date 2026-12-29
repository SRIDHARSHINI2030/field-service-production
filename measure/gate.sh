#!/usr/bin/env bash
# The questions that a change has to pass before it is released. Each one can be asked alone.
#
#   gate.sh tests <version>      Have all tests of this version of the website passed on GitHub?
#   gate.sh passwords <folder> [branch]   Is there a password or key anywhere in the history? Without a branch: in all of them
#   gate.sh settings <folder>    Is there an unsafe setting in what we give to Kubernetes?
#   gate.sh holes <image>        Does the image have a known hole for which there is a repair?
#   gate.sh signature <image>    Did our own workflow build this image?
set -euo pipefail
export PATH=$PATH:${TOOLS:-$PWD/tools}
question=$1 what=$2
case $question in
  tests)
    state=$(curl -sSf ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
      "https://api.github.com/repos/SRIDHARSHINI2030/field-service-platform/commits/${what%%-*}/check-runs" |
      jq -r '[.check_runs[] | select(.name == "tests")] | sort_by(.started_at) | last | "\(.status // "missing") \(.conclusion // "")"')
    echo "Tests of $what: $state"
    [ "$state" = "completed success" ]
    ;;
  passwords) gitleaks git --no-banner --redact ${3:+"--log-opts=$3"} "$what" ;;
  settings) trivy config --quiet --severity HIGH,CRITICAL --exit-code 1 "$what" ;;
  holes) trivy image --quiet --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "$what" ;;
  signature)
    cosign verify "$what" \
      --certificate-identity-regexp '^https://github.com/SRIDHARSHINI2030/field-service-production/.github/workflows/(release|systems)\.yml@' \
      --certificate-oidc-issuer https://token.actions.githubusercontent.com >/dev/null
    ;;
  *) echo "tests, passwords, settings, holes or signature"; exit 2 ;;
esac
