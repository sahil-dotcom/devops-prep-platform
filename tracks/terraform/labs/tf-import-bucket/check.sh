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
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
B="tftrack-legacy-$suffix-$TF_VAR_account_id-$AWS_REGION-an"

if grep -qs '^import *{' *.tf; then r import-block "An import block adopts the bucket" true
else r import-block "An import block adopts the bucket" false "no import block in the .tf files: write import { to = ...  id = ... } in import.tf" import.tf; fi

addr=$(state_json | jq -r --arg b "$B" '[.values.root_module.resources[]? | select(.type == "aws_s3_bucket" and .values.bucket == $b)][0].address // empty')
if [ -n "$addr" ]; then r in-state "State holds the hand-made bucket" true
else r in-state "State holds the hand-made bucket" false "no aws_s3_bucket for $B in state: import it, then terraform apply" main.tf; fi

# A recreated bucket would have lost the object the colleague put in it.
if retry aws s3api head-object --bucket "$B" --key marker.txt; then r not-recreated "The bucket is the original one, with its marker.txt" true
else r not-recreated "The bucket is the original one, with its marker.txt" false "s3://$B/marker.txt is gone: the bucket was deleted or emptied. Press Reset to start again"; fi

tags=$(aws s3api get-bucket-tagging --bucket "$B" --output json 2>/dev/null | jq -c '[.TagSet[] | {(.Key): .Value}] | add // {}')
[ -n "$tags" ] || tags='{}' # no tags at all: get-bucket-tagging fails with NoSuchTagSet
if [ "$(echo "$tags" | jq -r '.team == "finance" and .env == "prod"')" = true ]; then r tags-kept "The business tags team = finance and env = prod are unchanged" true
else
  shown=$(echo "$tags" | jq -r 'to_entries | map("\(.key)=\(.value)") | join(", ")' | tr -d '"\\')
  r tags-kept "The business tags team = finance and env = prod are unchanged" false "the bucket's tags in AWS are: ${shown:-none}. Put team = finance and env = prod in the resource's tags" main.tf
fi

code=$(tf_plan_code)
case "$code" in
  0) r clean-plan "terraform plan has nothing to change" true ;;
  2) r clean-plan "terraform plan has nothing to change" false "the plan still has changes: read it, then terraform apply" main.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan has nothing to change" false "terraform plan failed: see the log" main.tf ;;
esac
exit 0
