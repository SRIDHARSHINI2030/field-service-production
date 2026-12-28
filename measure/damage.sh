#!/usr/bin/env bash
# Damages the newest full backup on purpose, to see whether the weekly restore notices it.  damage.sh live
# The lock of the store does not stop this: the good version stays there, but a damaged one lies on top of it.
set -euo pipefail
KUBECONFIG="$(cd "$(dirname "$0")/../systems" && pwd)/$1.kubeconfig"
export KUBECONFIG
database=$(kubectl -n website get configmap versions -o jsonpath='{.data.database}')
main=$(kubectl -n website get cluster "$database" -o jsonpath='{.status.currentPrimary}')
key() { kubectl -n website get secret backup-store -o jsonpath="{.data.$1}" | base64 -d; }
kubectl -n website exec "$main" -c plugin-barman-cloud -- env HOME=/tmp A="$(key accessKey)" S="$(key secretKey)" D="$database" python3 -c "
import os, boto3
from botocore.config import Config
s = boto3.client('s3', endpoint_url='http://store.backup-store:8333', region_name='us-east-1', aws_access_key_id=os.environ['A'], aws_secret_access_key=os.environ['S'], config=Config(s3={'addressing_style': 'path'}))
files = [f['Key'] for page in s.get_paginator('list_objects_v2').paginate(Bucket='backups', Prefix=os.environ['D'] + '/base/') for f in page.get('Contents', []) if 'data.tar' in f['Key']]
newest = max(files)
whole = s.get_object(Bucket='backups', Key=newest)['Body'].read()
s.put_object(Bucket='backups', Key=newest, Body=whole[:len(whole) // 2])
print(newest, 'has only its first half now')
"
