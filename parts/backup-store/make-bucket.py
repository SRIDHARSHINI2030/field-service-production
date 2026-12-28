"""Makes the place for the backups. What is written there cannot be changed or deleted for a week, not even with the keys
of this store. Whoever breaks into the website can stop new backups, but cannot destroy the old ones."""

import os
import time

import boto3
from botocore.config import Config
from botocore.exceptions import ClientError, EndpointConnectionError

DAYS = 7
store = boto3.client("s3", endpoint_url="http://store:8333", region_name="us-east-1", config=Config(s3={"addressing_style": "path"}),
                     aws_access_key_id=os.environ["ACCESS_KEY"], aws_secret_access_key=os.environ["SECRET_KEY"])
for _ in range(60):
    try:
        store.create_bucket(Bucket="backups", ObjectLockEnabledForBucket=True)
        break
    except EndpointConnectionError:
        time.sleep(1)
    except ClientError as error:
        if error.response["Error"]["Code"] not in ("BucketAlreadyExists", "BucketAlreadyOwnedByYou"):
            raise
        break
store.put_object_lock_configuration(Bucket="backups", ObjectLockConfiguration={
    "ObjectLockEnabled": "Enabled", "Rule": {"DefaultRetention": {"Mode": "COMPLIANCE", "Days": DAYS}}})
print(f"Backups are kept for at least {DAYS} days.")
