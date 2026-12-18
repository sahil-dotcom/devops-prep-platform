#!/bin/sh
# Shared Terraform Lab teardown, copied from tracks/terraform/lab-template: destroy everything in the local state.
# Succeeds when nothing exists. A Lab with a state bucket also deletes its state objects; one that makes resources outside state deletes them by tag.
# This Lab's state is in the state bucket. The bucket is versioned, so older versions of the state still hold the leaked password:
# after the destroy, every version of the Attempt's objects goes.
set -e -o pipefail
key="attempts/$TF_VAR_attempt/terraform.tfstate"
bucket=false
aws s3api head-bucket --bucket "$TF_VAR_state_bucket" >/dev/null 2>&1 && bucket=true
if $bucket && aws s3 cp "s3://$TF_VAR_state_bucket/$key" /tmp/remote.tfstate --quiet 2>/dev/null &&
   [ "$(jq '[.resources[]? | select(.mode == "managed")] | length' /tmp/remote.tfstate)" != 0 ]; then
  rm -f /tmp/remote.tfstate
  terraform init -reconfigure -input=false -backend-config="bucket=$TF_VAR_state_bucket" -backend-config="key=$key" >/dev/null
  terraform destroy -auto-approve -input=false -lock=false
else
  rm -f /tmp/remote.tfstate
  echo "Nothing in state to destroy."
fi
if $bucket; then
  aws s3api list-object-versions --bucket "$TF_VAR_state_bucket" --prefix "attempts/$TF_VAR_attempt/" --output json |
    jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}] | range(0; length; 1000) as $i | {Objects: .[$i:$i + 1000], Quiet: true}' |
    while read -r batch; do aws s3api delete-objects --bucket "$TF_VAR_state_bucket" --delete "$batch" >/dev/null; done
  echo "deleted s3://$TF_VAR_state_bucket/attempts/$TF_VAR_attempt/, every version"
fi
