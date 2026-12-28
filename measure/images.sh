#!/usr/bin/env bash
# Builds the images that Git asks for, unless they are already in the store.  images.sh [push]
set -euo pipefail
cd "$(dirname "$0")/.."
store=ghcr.io/sridharshini2030
code=https://github.com/SRIDHARSHINI2030/field-service-platform.git

awk '/newTag:/ {print $2}' website/*/kustomization.yaml | sort -u | while read -r version; do
  if docker manifest inspect "$store/field-service-website:$version" >/dev/null 2>&1 &&
    docker manifest inspect "$store/field-service-made-up-work:$version" >/dev/null 2>&1; then
    echo "Version $version is already in the store."
    continue
  fi
  folder=$(mktemp -d)
  git clone -q "$code" "$folder"
  git -C "$folder" checkout -q "$version"
  docker build -t "$store/field-service-website:$version" "$folder"
  docker build -t "$store/field-service-made-up-work:$version" -f measure/made-up-work.Dockerfile "$folder/data"
  if [ "${1:-}" = push ]; then
    docker push -q "$store/field-service-website:$version"
    docker push -q "$store/field-service-made-up-work:$version"
  fi
done
