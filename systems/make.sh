#!/usr/bin/env bash
# Makes a system from nothing, or brings it up to date, and waits until the website works:  make.sh live
set -euo pipefail
cd "$(dirname "$0")"
system=$1
terraform init -input=false >/dev/null
terraform workspace select -or-create "$system" >/dev/null
terraform apply -input=false -auto-approve -var-file="$system.tfvars" | ./quiet.sh
./wait.sh "$system"
