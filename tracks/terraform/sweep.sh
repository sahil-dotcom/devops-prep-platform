#!/bin/sh
# The startup sweep, run by the backend in a throwaway Terraform sandbox with fresh Lab-role credentials.
# Arguments: the AttemptIds to keep (the Active and Starting Attempts in this database).
# Environment: AWS_REGION, STATE_BUCKET, and STATE_BUCKET_EXISTS (1 while the app records the state bucket as created, else 0).
# Deletes every resource tagged Track=terraform whose AttemptId tag is not one of them, then, when the state bucket exists,
# the state keys attempts/<AttemptId>/ of every other Attempt, with all versions. Prints each deletion and a summary line.
# Never touched: resources with no or an empty AttemptId tag (the bootstrap's carry only Project=tftrack-bootstrap),
# and self-test runs (selftest-<random>), whose step 7 cleans up their own.
set -u -o pipefail
keep=" $* "
deleted=0 failed=0 states=0

skipped() {
  case "$1" in ""|None|selftest-*) return 0 ;; esac
  case "$keep" in *" $1 "*) return 0 ;; esac; return 1
}

# Every version and delete marker in bucket $1 (under prefix $2 when given), 1000 per call.
delete_versions() {
  aws s3api list-object-versions --bucket "$1" ${2:+--prefix "$2"} --output json |
    jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}] | range(0; length; 1000) as $i | {Objects: .[$i:$i + 1000], Quiet: true}' |
    while read -r batch; do aws s3api delete-objects --bucket "$1" --delete "$batch" >/dev/null || return 1; done
}

# One resource by its ARN, with the command for its service. The Lab role allows only these services (and the Resource Groups Tagging API, for the listing).
delete() {
  case "$1" in
    arn:aws:s3:::*)
      bucket=${1#arn:aws:s3:::}
      [ "$bucket" = "$STATE_BUCKET" ] && { echo "refusing to delete the state bucket $bucket"; return 1; }
      delete_versions "$bucket" && aws s3api delete-bucket --bucket "$bucket" ;;
    arn:aws:sqs:*)
      url=$(aws sqs get-queue-url --queue-name "${1##*:}" --query QueueUrl --output text) && aws sqs delete-queue --queue-url "$url" ;;
    arn:aws:sns:*)
      aws sns delete-topic --topic-arn "$1" ;;
    arn:aws:ssm:*:parameter/*)
      # A hierarchical name (/a/b) loses its leading slash in the ARN; a plain name has none.
      name=${1#*:parameter/}
      case "$name" in */*) name="/$name" ;; esac
      aws ssm delete-parameter --name "$name" ;;
    arn:aws:dynamodb:*:table/*)
      aws dynamodb delete-table --table-name "${1#*:table/}" >/dev/null ;;
    *)
      echo "cannot delete $1: not a service the Track uses"; return 1 ;;
  esac
}

# ARN and AttemptId per line; "None" when a resource has no AttemptId tag (GetResources also returns once-tagged resources with no tags).
resources=$(aws resourcegroupstaggingapi get-resources --tag-filters Key=Track,Values=terraform \
  --query 'ResourceTagMappingList[].[ResourceARN, Tags[?Key==`AttemptId`].Value | [0]]' --output text) || { echo "GetResources failed"; exit 1; }

while read -r arn attempt; do
  [ -n "$arn" ] && ! skipped "$attempt" || continue
  if delete "$arn"; then echo "deleted $arn (Attempt $attempt)"; deleted=$((deleted + 1))
  else echo "FAILED to delete $arn (Attempt $attempt)"; failed=$((failed + 1)); fi
done <<EOF
$resources
EOF

# State keys: listed from the bucket, not from the resources, so an Attempt whose resources are already gone loses its state too.
# Without the bucket there are none: Labs keep local state, and only the state bucket Labs write keys there.
prefixes=
if [ "${STATE_BUCKET_EXISTS:-0}" = 1 ]; then
  prefixes=$(aws s3api list-object-versions --bucket "$STATE_BUCKET" --prefix attempts/ --delimiter / \
    --query 'CommonPrefixes[].Prefix' --output text) || { echo "listing the state bucket failed"; exit 1; }
fi

for prefix in $prefixes; do
  attempt=${prefix#attempts/}; attempt=${attempt%/}
  ! skipped "$attempt" || continue # also the "None" of an empty listing
  if delete_versions "$STATE_BUCKET" "$prefix"; then echo "deleted s3://$STATE_BUCKET/$prefix (Attempt $attempt)"; states=$((states + 1))
  else echo "FAILED to delete s3://$STATE_BUCKET/$prefix (Attempt $attempt)"; failed=$((failed + 1)); fi
done

echo "summary: deleted $deleted resources and the state of $states Attempts; kept Attempts:${keep% }; $failed failures"
[ "$failed" -eq 0 ]
