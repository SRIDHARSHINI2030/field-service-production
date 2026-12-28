#!/usr/bin/env bash
# Small disks for the machines of the databases, so that one can really be full without touching the disk of this computer.
#
#   disks.sh make <folder> <size, like 4G>     one disk for each of three machines
#   disks.sh delete <folder>
#
# Each one has a reserve of 400 MB: a file that only takes room. Deleting it gives time to repair in peace.
# Give the folder to Terraform as TF_VAR_disks.
set -euo pipefail
step=$1 folder=$2
as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }
for number in 1 2 3; do
  case $step in
    make)
      mkdir -p "$folder/$number"
      truncate -s "$3" "$folder/$number.img"
      mkfs.ext4 -q -m 0 "$folder/$number.img"
      as_root mount -o loop "$folder/$number.img" "$folder/$number"
      as_root fallocate -l 400M "$folder/$number/reserve"
      ;;
    delete)
      as_root umount "$folder/$number" || true
      rm -rf "${folder:?}/$number.img" "${folder:?}/$number"
      ;;
  esac
done
