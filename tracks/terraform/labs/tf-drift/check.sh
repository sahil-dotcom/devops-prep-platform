#!/bin/sh
# One JSON Result per line on stdout. Shared helpers first, copied from tracks/terraform/lab-template/check.sh.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
export TF_IN_AUTOMATION=1 TF_INPUT=0
# AWS reads right after an apply can lag: up to about 15 s.
retry() { for _ in $(seq 15); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }
# 0 no changes, 1 error, 2 changes. Never applies; -lock=false because locking is not under test.
tf_plan_code() { terraform plan -detailed-exitcode -lock=false -input=false -out=/tmp/check.tfplan >/tmp/plan.log 2>&1; echo $?; }
plan_json() { terraform show -json /tmp/check.tfplan; }
# State as JSON, read once per check: every terraform show starts the AWS provider, which takes seconds on one CPU.
rm -f /tmp/state.json
state_json() { [ -s /tmp/state.json ] || terraform show -json >/tmp/state.json 2>/dev/null; cat /tmp/state.json; }
# One attribute of a resource in state, by address.
addr_attr() { state_json | jq -r --arg a "$1" --arg k "$2" '.values.root_module.resources[]? | select(.address == $a) | .values[$k] // empty'; }

# The four ids below, on every run.
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
b="tftrack-logs-$suffix-$TF_VAR_account_id-$AWS_REGION-an"
q="tftrack-jobs-$suffix"

aws_retention() {
  url=$(aws sqs get-queue-url --queue-name "$q" --query QueueUrl --output text) &&
    aws sqs get-queue-attributes --queue-url "$url" --attribute-names MessageRetentionPeriod --query Attributes.MessageRetentionPeriod --output text
}
# Attribute changes on a queue can take a while to show.
kept_14d() { [ "$(aws_retention)" = 1209600 ]; }
retry kept_14d || true
in_aws=$(aws_retention 2>/dev/null); in_state=$(addr_attr aws_sqs_queue.jobs message_retention_seconds)
if [ "$in_aws" = 1209600 ] && [ "$in_state" = 1209600 ]; then r retention-codified "The queue keeps 14 days of messages, in AWS and in state" true
else r retention-codified "The queue keeps 14 days of messages, in AWS and in state" false "message retention is ${in_aws:-unknown} s in AWS and ${in_state:-unknown} s in state; the team keeps 1209600 (14 days): put it in main.tf, then terraform apply" main.tf; fi

# No retry: each AWS CLI call takes seconds on one CPU, and 15 of them on the untouched tags took Check past 2 minutes.
tags=$(aws s3api get-bucket-tagging --bucket "$b" --output json 2>/dev/null | jq -c '[.TagSet[] | {(.Key): .Value}] | add // {}')
[ -n "$tags" ] || tags='{}' # no tags at all: get-bucket-tagging fails with NoSuchTagSet
if [ "$(echo "$tags" | jq -r '.retention == "30d" and (has("debug") | not)')" = true ]; then r tags-reverted "The bucket is tagged retention = 30d again, with no debug tag" true
else
  shown=$(echo "$tags" | jq -r 'to_entries | map("\(.key)=\(.value)") | join(", ")' | tr -d '"\\')
  r tags-reverted "The bucket is tagged retention = 30d again, with no debug tag" false "the bucket's tags in AWS are: ${shown:-none}. Keep the code's tags and terraform apply to put them back" main.tf
fi

# Hiding the drift is not reconciling it.
if grep -qs ignore_changes *.tf; then r no-ignore "No ignore_changes hides the drift" false "remove ignore_changes: the code should say what AWS has" main.tf
else r no-ignore "No ignore_changes hides the drift" true; fi

code=$(tf_plan_code)
case "$code" in
  0) r clean-plan "terraform plan has nothing to change" true ;;
  2) r clean-plan "terraform plan has nothing to change" false "the plan still has changes: read it, then terraform apply" main.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan has nothing to change" false "terraform plan failed: see the log" main.tf ;;
esac
exit 0
