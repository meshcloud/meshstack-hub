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

# stdout and stderr only reach the system log, which application teams may not see.
fail() {
  echo "$1" | tee -a "$MESHSTACK_USER_MESSAGE" >&2
  exit 1
}

bucket=$(tofu output -raw bucket_name)

# A plain plan changes nothing either, and unlike -refresh-only, where a failed data source
# postcondition is only a warning, it fails on the postcondition in main.tf.
echo "Checking that the bucket $bucket is empty before deleting it..."
if ! plan_output=$(tofu plan -input=false -no-color -var check_empty=true 2>&1); then
  echo "$plan_output" >&2
  if grep -q "Resource postcondition failed" <<<"$plan_output"; then
    fail "The bucket $bucket still holds objects or object versions. Empty it, old versions included, then delete the building block again."
  fi
  fail "Could not check whether the bucket $bucket is empty, so it was not deleted. Ask your platform team to look at the run's system log."
fi
echo "The bucket is empty."
