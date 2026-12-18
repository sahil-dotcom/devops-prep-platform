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
B="tftrack-shared-$suffix-$TF_VAR_account_id-$AWS_REGION-an"
q="tftrack-events-$suffix"

if retry aws s3api head-object --bucket "$B" --key keep.txt; then r bucket-alive "The bucket and its keep.txt still exist" true
else r bucket-alive "The bucket and its keep.txt still exist" false "s3://$B/keep.txt is gone: Terraform deleted the bucket or emptied it. Press Reset to start again, and plan before you apply" main.tf; fi

inst=$(state_json | jq -r '.values.root_module.resources[]? | select(.type == "aws_s3_bucket") | .address')
if [ -z "$inst" ]; then r not-in-state "State no longer holds the bucket" true
else r not-in-state "State no longer holds the bucket" false "state still has $(echo "$inst" | tr '\n' ' ' | tr -d '"\\')- replace its resource block with a removed block, then terraform apply" main.tf; fi

# Same name means same URL, so only the creation time tells the original queue from a new one.
url=$(aws sqs get-queue-url --queue-name "$q" --query QueueUrl --output text 2>/dev/null) &&
  now=$(aws sqs get-queue-attributes --queue-url "$url" --attribute-names CreatedTimestamp --query Attributes.CreatedTimestamp --output text 2>/dev/null) || now=
if [ -z "$(addr_attr aws_sqs_queue.events name)" ]; then r queue-kept "The queue is untouched and still in state" false "aws_sqs_queue.events is not in state: keep its resource block in main.tf" main.tf
elif [ -z "$now" ]; then r queue-kept "The queue is untouched and still in state" false "$q does not exist. Press Reset to start again" main.tf
elif [ "$now" != "$(cat /var/lab/created-events 2>/dev/null)" ]; then r queue-kept "The queue is untouched and still in state" false "$q was deleted and created again. Press Reset to start again" main.tf
else r queue-kept "The queue is untouched and still in state" true; fi

code=$(tf_plan_code)
case "$code" in
  0) r clean-plan "terraform plan has nothing to change" true ;;
  2) r clean-plan "terraform plan has nothing to change" false "the plan still has changes: read it, then terraform apply" main.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan has nothing to change" false "terraform plan failed: see the log" main.tf ;;
esac
exit 0
