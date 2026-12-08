#!/usr/bin/env bash
# On DESTROY, fail within seconds when the bucket still holds objects, instead of letting the
# destroy wait 20 minutes for OVHcloud to give up on a bucket that is not empty.
set -euo pipefail

if [ "$1" != "DESTROY" ]; then
  exit 0
fi

# Nothing to check once the bucket is gone, e.g. on a retry after a partial destroy.
if ! tofu state list | grep -qx 'ovh_cloud_storage_object_bucket.this'; then
  exit 0
fi

echo "Checking that the bucket is empty before deleting it..."
tofu plan -refresh-only -input=false -no-color -var check_empty=true >/dev/null
echo "The bucket is empty."
