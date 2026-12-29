#!/usr/bin/env bash
# Builds the images that Git asks for, unless they are already in the store.
#
#   images.sh [push]                      the versions of both systems and of the made-up data
#   images.sh [push] <version> <before>   one version of the website, and the version that is running until now
#   images.sh [push] data <version>       the made-up data as it was in that version
#
# A version is a commit of the website. With a number behind it, like a3fa0ff-3, the same code is built once more as a version
# of its own: for measuring many releases in a row.
#
# With REPAIR=yes an image that is already there is built again when a hole has become known in it for which there is a repair.
set -euo pipefail
cd "$(dirname "$0")/.."
store=ghcr.io/sridharshini2030
code=https://github.com/SRIDHARSHINI2030/field-service-platform.git
push=no
if [ "${1:-}" = push ]; then push=yes; shift; fi

there() { docker manifest inspect "$store/$1:$2" >/dev/null 2>&1; }

# source <version>: a folder with the code of that version
source_of() {
  local folder
  folder=$(mktemp -d)
  git clone -q "$code" "$folder"
  git -C "$folder" checkout -q "$1"
  echo "$folder"
}

finish() {
  if [ "$push" = yes ]; then docker push -q "$1"; fi
}

# The new version brings along the scripts of the one before. That is only possible if its image is there.
website() {
  local version=$1 before=$2 image=$store/field-service-website:$1
  if there field-service-website "$version"; then
    if [ "${REPAIR:-no}" = no ] || measure/gate.sh holes "$image" >/dev/null 2>&1; then echo "$image is already in the store."; return; fi
    echo "$image has a known hole and is built again."
  fi
  local with=(--build-arg "VERSION=$version")
  if there field-service-website "$before"; then with+=(--build-arg "BEFORE=$store/field-service-website:$before"); fi
  docker build -q -t website-as-written "${with[@]}" "$(source_of "${version%%-*}")"
  docker build -q -t "$image" --no-cache --build-arg IMAGE=website-as-written measure/repaired
  finish "$image"
}

made_up_work() {
  local image=$store/field-service-made-up-work:$1
  if there field-service-made-up-work "$1"; then echo "$image is already in the store."; return; fi
  docker build -q -t "$image" -f made-up-work/Dockerfile "$(source_of "$1")/data"
  finish "$image"
}

if [ $# = 2 ]; then
  if [ "$1" = data ]; then made_up_work "$2"; else website "$1" "$2"; fi
  exit
fi
number() { awk -F'"' -v name="  $2:" 'index($0, name) == 1 {print $2}' "website/$1/versions.yaml"; }
for system in test live; do
  # The one before is needed first, because its scripts go into the next one.
  website "$(number $system before)" none
  website "$(number $system now)" "$(number $system before)"
done
made_up_work "$(awk '/newTag:/ {print $2}' made-up-work/kustomization.yaml)"
