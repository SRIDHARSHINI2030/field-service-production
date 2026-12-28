"""Makes the keys of the backup store once: one for the website, which can add and read, and one for this store itself,
which sets the rules. They are never shown. This script can create secrets, but not read or change any."""

import json
import secrets
import ssl
import urllib.error
import urllib.request

HERE = "/var/run/secrets/kubernetes.io/serviceaccount"
token = open(f"{HERE}/token").read()
website, itself = ({"accessKey": secrets.token_hex(10), "secretKey": secrets.token_hex(24)} for _ in range(2))
rules = {"identities": [
    {"name": "website", "credentials": [website], "actions": [f"{right}:backups" for right in ("Read", "Write", "List", "Tagging")]},
    {"name": "itself", "credentials": [itself], "actions": ["Admin"]},
]}

for space, name, content in (
    ("backup-store", "store", {"s3.json": json.dumps(rules)}),
    ("backup-store", "itself", itself),
    ("website", "backup-store", website),
):
    request = urllib.request.Request(
        f"https://kubernetes.default.svc/api/v1/namespaces/{space}/secrets",
        json.dumps({"metadata": {"name": name}, "stringData": content}).encode(),
        {"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    try:
        urllib.request.urlopen(request, context=ssl.create_default_context(cafile=f"{HERE}/ca.crt"))
        print(f"{space}/{name} is made.")
    except urllib.error.HTTPError as error:
        if error.code != 409:
            raise
        # The store has its keys already. A second set would lock the website out.
        print(f"{space}/{name} is already there.")
        break
