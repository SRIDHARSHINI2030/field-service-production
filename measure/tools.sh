#!/usr/bin/env bash
# Fetches the programs that look for faults, each in one exact version, and compares them with the checksum that was
# written down when they were chosen.  tools.sh <folder> [trivy] [gitleaks] [cosign]      without a name: all three
set -euo pipefail
folder=$1
shift
[ $# -gt 0 ] || set -- trivy gitleaks cosign
mkdir -p "$folder"
cd "$folder"
fetch() {
  curl -sSfL --retry 3 -o "$1" "$2"
  echo "$3  $1" | sha256sum --check --quiet
}
for tool in "$@"; do
  case $tool in
    trivy)
      fetch trivy.tar.gz https://github.com/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz \
        c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6
      tar xzf trivy.tar.gz trivy && rm trivy.tar.gz
      ;;
    gitleaks)
      fetch gitleaks.tar.gz https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz \
        551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
      tar xzf gitleaks.tar.gz gitleaks && rm gitleaks.tar.gz
      ;;
    cosign)
      fetch cosign https://github.com/sigstore/cosign/releases/download/v3.1.7/cosign-linux-amd64 \
        51c91de4d1a42872db0067b48518175e8cb08f6c1d53c21bdc8cb1c552f53afe
      chmod +x cosign
      ;;
    *) echo "trivy, gitleaks or cosign"; exit 2 ;;
  esac
done
