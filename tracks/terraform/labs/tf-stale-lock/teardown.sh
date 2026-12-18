#!/bin/sh
# Shared Terraform Lab teardown, copied from tracks/terraform/lab-template: destroy everything in the local state.
# Succeeds when nothing exists. A Lab with a state bucket also deletes its state objects; one that makes resources outside state deletes them by tag.
# This Lab has only SQS queues, its state is in the state bucket and may still be locked, and a DLQ never imported is outside state.
# So the queues go with the AWS CLI: those in the remote state, and every queue tagged with this Attempt (GetResources can miss one made
# seconds ago). terraform destroy would also wait about 45 s per queue and could pass teardown's fixed 180 s.
# Then every version of the Attempt's state objects, the lock file included.
set -e -o pipefail
key="attempts/$TF_VAR_attempt/terraform.tfstate"
bucket=false
aws s3api head-bucket --bucket "$TF_VAR_state_bucket" >/dev/null 2>&1 && bucket=true
queues=
if $bucket && aws s3 cp "s3://$TF_VAR_state_bucket/$key" /tmp/remote.tfstate --quiet 2>/dev/null; then
  queues=$(jq -r '.resources[]? | select(.type == "aws_sqs_queue" and .mode == "managed") | .instances[].attributes.name' /tmp/remote.tfstate)
fi
tagged=$(aws resourcegroupstaggingapi get-resources --resource-type-filters sqs --tag-filters "Key=AttemptId,Values=$TF_VAR_attempt" \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | sed -n 's/^arn:aws:sqs:.*:\([^:]*\)$/\1/p')
for q in $(printf '%s\n%s\n' "$queues" "$tagged" | sort -u); do
  url=$(aws sqs get-queue-url --queue-name "$q" --query QueueUrl --output text 2>/dev/null) || continue # already gone
  aws sqs delete-queue --queue-url "$url"
  echo "deleted the queue $q"
done
if $bucket; then
  aws s3api list-object-versions --bucket "$TF_VAR_state_bucket" --prefix "attempts/$TF_VAR_attempt/" --output json |
    jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}] | range(0; length; 1000) as $i | {Objects: .[$i:$i + 1000], Quiet: true}' |
    while read -r batch; do aws s3api delete-objects --bucket "$TF_VAR_state_bucket" --delete "$batch" >/dev/null; done
  echo "deleted s3://$TF_VAR_state_bucket/attempts/$TF_VAR_attempt/, every version"
fi
