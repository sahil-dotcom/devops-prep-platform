#!/bin/sh
# The Terraform Track page's state bucket buttons, run by the backend in a throwaway Terraform sandbox with fresh Lab-role credentials.
# Argument: create or delete. Environment: AWS_REGION, STATE_BUCKET (tftrack-state-<account>-<region>).
# create: the bucket, versioning, and the tag Project=tftrack-state (never Track or AttemptId, so the startup sweep never matches it).
#   Succeeds when the bucket already exists. Private through the bootstrap's account-wide S3 Block Public Access.
# delete: every object version and delete marker, then the bucket. Succeeds when the bucket does not exist.
set -eu -o pipefail
b=$STATE_BUCKET

# Only a 404 means it is not there: a 403 (another account's name, or the budget's deny) stops the script.
exists() {
  err=$(aws s3api head-bucket --bucket "$b" 2>&1) && return 0
  case "$err" in *"(404)"*) return 1 ;; esac
  echo "$err"; exit 1
}

# Every version and delete marker in the bucket, 1000 per call (as in sweep.sh).
delete_versions() {
  aws s3api list-object-versions --bucket "$b" --output json |
    jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}] | range(0; length; 1000) as $i | {Objects: .[$i:$i + 1000], Quiet: true}' |
    while read -r batch; do aws s3api delete-objects --bucket "$b" --delete "$batch" >/dev/null; done
}

case "${1:-}" in
  create)
    if exists; then echo "s3://$b already exists"
    # us-east-1 refuses a LocationConstraint naming itself; every other region needs one.
    elif [ "$AWS_REGION" = us-east-1 ]; then aws s3api create-bucket --bucket "$b" >/dev/null && echo "created s3://$b"
    else aws s3api create-bucket --bucket "$b" --create-bucket-configuration "LocationConstraint=$AWS_REGION" >/dev/null && echo "created s3://$b"; fi
    aws s3api put-bucket-versioning --bucket "$b" --versioning-configuration Status=Enabled
    aws s3api put-bucket-tagging --bucket "$b" --tagging 'TagSet=[{Key=Project,Value=tftrack-state}]'
    echo "s3://$b is versioned and tagged Project=tftrack-state" ;;
  delete)
    if ! exists; then echo "s3://$b does not exist"; exit 0; fi
    delete_versions
    aws s3api delete-bucket --bucket "$b"
    echo "deleted every version in s3://$b, then the bucket" ;;
  *)
    echo "usage: state-bucket.sh create|delete"; exit 2 ;;
esac
