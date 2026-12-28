#!/usr/bin/env bash
# Builds the images that Git asks for, unless they are already in the store.  images.sh [push]
set -euo pipefail
cd "$(dirname "$0")/.."
store=ghcr.io/sridharshini2030
push=${1:-}
code=https://github.com/SRIDHARSHINI2030/field-service-platform.git

# build <name of the image> <version>
build() {
  local image=$store/$1:$2 folder
  if docker manifest inspect "$image" >/dev/null 2>&1; then
    echo "$image is already in the store."
    return
  fi
  folder=$(mktemp -d)
  git clone -q "$code" "$folder"
  git -C "$folder" checkout -q "$2"
  case $1 in
    field-service-website) docker build -t "$image" "$folder" ;;
    field-service-made-up-work) docker build -t "$image" -f made-up-work/Dockerfile "$folder/data" ;;
  esac
  if [ "$push" = push ]; then docker push -q "$image"; fi
}

versions() { awk '/newTag:/ {print $2}' "$@" | sort -u; }

for version in $(versions website/*/kustomization.yaml); do build field-service-website "$version"; done
build field-service-made-up-work "$(versions made-up-work/kustomization.yaml)"
