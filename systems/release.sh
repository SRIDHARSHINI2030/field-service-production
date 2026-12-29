#!/usr/bin/env bash
# Releases a version. Only two numbers in Git are changed here, everything else happens in the system by itself.
# When the system has taken the version back, the numbers in Git are set back too, so that both say the same.
#
#   release.sh <system> <version> <Git repository> <branch the system follows> [file for the times]
#
# Ends with 0 when everybody has the new version, with 3 when it was taken back.
set -euo pipefail
system=$1 version=$2 repository=$3 branch=$4 times=${5:-/dev/stdout}
# This script works in another folder later.
[[ $times == /* ]] || times=$PWD/$times
KUBECONFIG="$(cd "$(dirname "$0")" && pwd)/$system.kubeconfig"
# In GitHub Actions with the small rights of the release run, see release_login.sh.
if [ -f "${KUBECONFIG%.kubeconfig}.release.kubeconfig" ]; then KUBECONFIG=${KUBECONFIG%.kubeconfig}.release.kubeconfig; fi
export KUBECONFIG
file=website/$system/versions.yaml
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rollout() { kubectl -n website get rollout website -o json; }
# Two jobs run before the website: one looks after the secrets, one changes the tables. When one of them fails, the new
# version never starts, and the old one goes on.
failed_job() {
  kubectl -n website get jobs -o json | jq -r --arg version ":$version" '
    .items[] | select((.spec.template.spec.containers[0].image | endswith($version)) and any(.status.conditions[]?; .type == "Failed" and .status == "True")) | .metadata.name' | head -1
}
now() { date +%s; }

git clone -q --depth 5 --branch "$branch" "$repository" "$work"
cd "$work"
git config user.name "${GIT_NAME:-$(git log -1 --format=%an)}"
git config user.email "${GIT_EMAIL:-$(git log -1 --format=%ae)}"
before=$(awk -F'"' '/^  now:/ {print $2}' "$file")
if [ "$before" = "$version" ]; then
  echo "$system already has version $version."
  exit 0
fi
sed -i -e "s/^  now: .*/  now: \"$version\"/" -e "s/^  before: .*/  before: \"$before\"/" "$file"
git commit -qam "Release $version in the $system system"
git push -q origin "$branch"
start=$(now)
echo "Version $version is in Git instead of $before."

last="" seen="" changed=$start
while true; do
  state=$(rollout | jq -r --arg version ":$version" '
    (.spec.template.spec.containers[0].image | endswith($version)) as $told
    | ((.metadata.generation | tostring) == (.status.observedGeneration | tostring)) as $read
    | if ($told and $read) | not then "waiting for Argo CD"
      elif .status.abort == true then "taken back: \(.status.message // "")"
      elif (.status.phase == "Healthy") and (.status.stableRS == .status.currentPodHash) then "everybody"
      else "\(.status.canary.weights.canary.weight // 0) % have it, \(.status.phase)" end')
  if [ "$state" = "waiting for Argo CD" ]; then
    job=$(failed_job)
    if [ -n "$job" ]; then state="taken back: $job failed"; fi
  fi
  if [ "$state" != "$last" ]; then
    printf '%4ss  %s\n' "$(($(now) - start))" "$state"
    last=$state changed=$(now)
  fi
  # The system gives up a version that does not start after two minutes. Should it not do so, this does.
  if [[ $state == "0 % have it"* ]] && [ $(($(now) - changed)) -gt 180 ]; then state="taken back: not ready after three minutes"; fi
  if [ -z "$seen" ] && [ "$state" != "waiting for Argo CD" ]; then seen=$(now); fi
  case $state in
    everybody)
      printf '{"version": "%s", "result": "released", "seconds until Argo CD saw it": %s, "seconds until everybody had it": %s}\n' \
        "$version" "$((seen - start))" "$(($(now) - start))" >"$times"
      exit 0
      ;;
    "taken back"*)
      back=$(now)
      git revert --no-edit HEAD >/dev/null
      git commit -q --amend -m "Take back $version in the $system system, $before runs again"
      git push -q origin "$branch"
      until rollout | jq -e --arg version ":$before" '(.spec.template.spec.containers[0].image | endswith($version)) and .status.phase == "Healthy"' >/dev/null &&
        kubectl -n argocd get application website -o json | jq -e --arg commit "$(git rev-parse HEAD)" '.status.sync.status == "Synced" and .status.sync.revision == $commit' >/dev/null; do sleep 1; done
      printf '%4ss  Git says %s again, and the system is healthy\n' "$(($(now) - start))" "$before"
      printf '{"version": "%s", "result": "taken back", "reason": %s, "seconds until it was taken back": %s, "seconds until Git and the system said the same": %s}\n' \
        "$version" "$(jq -Rn --arg text "${state#taken back: }" '$text')" "$((back - start))" "$(($(now) - start))" >"$times"
      exit 3
      ;;
  esac
  if [ $(($(now) - start)) -gt "${PATIENCE:-900}" ]; then
    echo "Neither released nor taken back."
    exit 1
  fi
  sleep 1
done
