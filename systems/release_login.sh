#!/usr/bin/env bash
# Writes a file for kubectl that signs in as the release run of GitHub, without any password in it:  release_login.sh live
set -euo pipefail
cd "$(dirname "$0")"
system=$1
file=$system.release.kubeconfig
rm -f "$file"
address=$(kubectl --kubeconfig "$system.kubeconfig" config view --raw -o jsonpath='{.clusters[0].cluster.server}')
kubectl --kubeconfig "$system.kubeconfig" config view --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d >"$system.ca.crt"
export KUBECONFIG=$file
kubectl config set-cluster "$system" --server "$address" --certificate-authority "$system.ca.crt" --embed-certs >/dev/null
kubectl config set-credentials github --exec-api-version client.authentication.k8s.io/v1 --exec-interactive-mode Never --exec-command "$PWD/github/sign_in.sh" >/dev/null
kubectl config set-context release --cluster "$system" --user github >/dev/null
kubectl config use-context release >/dev/null
rm -f "$system.ca.crt"
echo "$PWD/$file"
