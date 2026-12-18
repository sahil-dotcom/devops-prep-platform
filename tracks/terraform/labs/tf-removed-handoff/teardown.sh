#!/bin/sh
# Shared Terraform Lab teardown, copied from tracks/terraform/lab-template: destroy everything in the local state.
# Succeeds when nothing exists. A Lab with a state bucket also deletes its state objects; one that makes resources outside state deletes them by tag.
# The handed-off bucket is outside state on purpose, and holds keep.txt, so destroy would leave it or fail on it:
# every bucket tagged with this Attempt goes first, with every version.
set -e -o pipefail
for arn in $(aws resourcegroupstaggingapi get-resources --resource-type-filters s3 --tag-filters "Key=AttemptId,Values=$TF_VAR_attempt" \
  --query 'ResourceTagMappingList[].ResourceARN' --output text); do
  b=${arn#arn:aws:s3:::}
  aws s3api head-bucket --bucket "$b" >/dev/null 2>&1 || continue # GetResources lists a deleted bucket for a few seconds
  aws s3api list-object-versions --bucket "$b" --output json |
    jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}] | range(0; length; 1000) as $i | {Objects: .[$i:$i + 1000], Quiet: true}' |
    while read -r batch; do aws s3api delete-objects --bucket "$b" --delete "$batch" >/dev/null; done
  aws s3api delete-bucket --bucket "$b"
  echo "deleted s3://$b"
done
if [ ! -s terraform.tfstate ] || [ "$(jq '.resources | length' terraform.tfstate)" = 0 ]; then
  echo "Nothing in state to destroy."
  exit 0
fi
terraform destroy -auto-approve -input=false
