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

# The five ids below, on every run.
b_addr=$(state_json | jq -r '[.values.root_module.resources[]? | select(.type == "aws_s3_bucket")][0].address // empty')
if [ -z "$b_addr" ]; then
  r in-state "State holds a bucket and its versioning" false "no aws_s3_bucket in state: write it in main.tf, then terraform apply" main.tf
  for c in "exists:The bucket exists in AWS" "versioning:Versioning is enabled in AWS" "tags:The bucket is tagged owner = learner and with this Attempt"; do
    r "${c%%:*}" "${c#*:}" false "not checked: no bucket in state"
  done
else
  B=$(addr_attr "$b_addr" bucket)
  v_addr=$(state_json | jq -r --arg b "$B" '[.values.root_module.resources[]? | select(.type == "aws_s3_bucket_versioning" and .values.bucket == $b)][0].address // empty')
  if [ -n "$v_addr" ]; then r in-state "State holds a bucket and its versioning" true
  else r in-state "State holds a bucket and its versioning" false "no aws_s3_bucket_versioning for $B in state: versioning is its own resource" main.tf; fi

  if retry aws s3api head-bucket --bucket "$B"; then r exists "The bucket exists in AWS" true
  else r exists "The bucket exists in AWS" false "aws s3api head-bucket cannot find $B"; fi

  status=$(aws s3api get-bucket-versioning --bucket "$B" --query Status --output text 2>/dev/null)
  [ "$status" = None ] && status=
  if [ "$status" = Enabled ]; then r versioning "Versioning is enabled in AWS" true
  else r versioning "Versioning is enabled in AWS" false "versioning on $B is ${status:-off}, not Enabled" main.tf; fi

  tags=$(aws s3api get-bucket-tagging --bucket "$B" --output json 2>/dev/null | jq -c '[.TagSet[] | {(.Key): .Value}] | add // {}')
  [ -n "$tags" ] || tags='{}' # no tags at all: get-bucket-tagging fails with NoSuchTagSet
  if [ "$(echo "$tags" | jq -r --arg a "$TF_VAR_attempt" '.owner == "learner" and .AttemptId == $a and .Track == "terraform"')" = true ]; then
    r tags "The bucket is tagged owner = learner and with this Attempt" true
  else
    shown=$(echo "$tags" | jq -r 'to_entries | map("\(.key)=\(.value)") | join(", ")' | tr -d '"\\')
    r tags "The bucket is tagged owner = learner and with this Attempt" false "the bucket's tags in AWS are: ${shown:-none}. Add owner = learner; the provider adds the others" main.tf
  fi
fi

code=$(tf_plan_code)
case "$code" in
  0) r clean-plan "terraform plan has nothing to change" true ;;
  2) r clean-plan "terraform plan has nothing to change" false "the plan still has changes: run terraform apply" main.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan has nothing to change" false "terraform plan failed: see the log" main.tf ;;
esac
exit 0
