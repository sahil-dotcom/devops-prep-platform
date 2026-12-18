#!/bin/sh
# Shared Terraform Lab teardown, copied from tracks/terraform/lab-template: destroy everything in the local state.
# Succeeds when nothing exists. A Lab with a state bucket also deletes its state objects; one that makes resources outside state deletes them by tag.
set -e -o pipefail
# First the hand-made bucket, with every version, whether or not the Learner imported it: without force_destroy, destroy fails on its objects.
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars 2>/dev/null || true)
b="tftrack-legacy-$suffix-$TF_VAR_account_id-$AWS_REGION-an"
if [ -n "$suffix" ] && aws s3api head-bucket --bucket "$b" >/dev/null 2>&1; then
  aws s3api list-object-versions --bucket "$b" --output json |
    jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}] | range(0; length; 1000) as $i | {Objects: .[$i:$i + 1000], Quiet: true}' |
    while read -r batch; do aws s3api delete-objects --bucket "$b" --delete "$batch" >/dev/null; done
  aws s3api delete-bucket --bucket "$b"
  echo "deleted s3://$b"
fi
if [ ! -s terraform.tfstate ] || [ "$(jq '.resources | length' terraform.tfstate)" = 0 ]; then
  echo "Nothing in state to destroy."
  exit 0
fi
terraform destroy -auto-approve -input=false
