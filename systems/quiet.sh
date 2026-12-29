#!/usr/bin/env bash
# Lets text through without private keys. Terraform prints the key of a cluster when it deletes it, and the logs are public.
sed -E -e '/BEGIN [A-Z ]*PRIVATE KEY/,/END [A-Z ]*PRIVATE KEY/d' -e 's/(client-key-data: ).*/\1left out/'
