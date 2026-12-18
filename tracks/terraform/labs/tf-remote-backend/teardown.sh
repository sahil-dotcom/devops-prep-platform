#!/bin/sh
# Shared Terraform Lab teardown, copied from tracks/terraform/lab-template: destroy everything in the local state.
# Succeeds when nothing exists. A Lab with a state bucket also deletes its state objects; one that makes resources outside state deletes them by tag.
# This Lab's state may be in S3 (migrated), local (never migrated), or both (migrated, local copy kept): destroy from each that holds resources.
# backend.tf is rewritten for each, so the Learner's half-written or not-yet-initialised backend never gets in the way.
set -e -o pipefail
key="attempts/$TF_VAR_attempt/terraform.tfstate"
holds() { [ -s "$1" ] && [ "$(jq '[.resources[]? | select(.mode == "managed")] | length' "$1")" != 0 ]; }
bucket=false
aws s3api head-bucket --bucket "$TF_VAR_state_bucket" >/dev/null 2>&1 && bucket=true
if $bucket && aws s3 cp "s3://$TF_VAR_state_bucket/$key" /tmp/remote.tfstate --quiet 2>/dev/null && holds /tmp/remote.tfstate; then
  printf 'terraform {\n  backend "s3" {\n    use_lockfile = true\n  }\n}\n' > backend.tf
  terraform init -reconfigure -input=false -backend-config="bucket=$TF_VAR_state_bucket" -backend-config="key=$key" >/dev/null
  terraform destroy -auto-approve -input=false
fi
if holds terraform.tfstate; then
  : > backend.tf
  terraform init -reconfigure -input=false >/dev/null
  terraform destroy -auto-approve -input=false
fi
# The Attempt's state objects, every version and delete marker: the state, its lock file, anything else under its prefix.
if $bucket; then
  aws s3api list-object-versions --bucket "$TF_VAR_state_bucket" --prefix "attempts/$TF_VAR_attempt/" --output json |
    jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}] | range(0; length; 1000) as $i | {Objects: .[$i:$i + 1000], Quiet: true}' |
    while read -r batch; do aws s3api delete-objects --bucket "$TF_VAR_state_bucket" --delete "$batch" >/dev/null; done
  echo "deleted s3://$TF_VAR_state_bucket/attempts/$TF_VAR_attempt/, every version"
fi
