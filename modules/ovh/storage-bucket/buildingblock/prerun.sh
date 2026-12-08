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

# A plain plan changes nothing either, and unlike -refresh-only, where a failed data source
# postcondition is only a warning, it fails on the postcondition in main.tf.
echo "Checking that the bucket is empty before deleting it..."
tofu plan -input=false -no-color -var check_empty=true >/dev/null
echo "The bucket is empty."
