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
# This Lab tests locking: its plan takes the lock.
tf_plan_locked_code() { terraform plan -detailed-exitcode -input=false >/tmp/plan.log 2>&1; echo $?; }

# The five ids below, on every run.
key="attempts/$TF_VAR_attempt/terraform.tfstate"
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
dlq="tftrack-billing-dlq-$suffix"

if ! aws s3api head-object --bucket "$TF_VAR_state_bucket" --key "$key.tflock" >/dev/null 2>&1; then r unlocked "The state is no longer locked" true
else r unlocked "The state is no longer locked" false "s3://$TF_VAR_state_bucket/$key.tflock is still there: read its ID in terraform plan's error, make sure its holder is gone, then terraform force-unlock <ID>"; fi

names=$(state_json | jq -r '.values.root_module.resources[]? | select(.type == "aws_sqs_queue") | .values.name' | sort | tr '\n' ' ')
if [ "$names" = "$(printf '%s\n' "tftrack-billing-$suffix" "$dlq" | sort | tr '\n' ' ')" ]; then r both-in-state "State holds the billing queue and its DLQ" true
else r both-in-state "State holds the billing queue and its DLQ" false "state has the queues: ${names:-none}- it needs tftrack-billing-$suffix and $dlq. Adopt the DLQ the runner made with an import block, then terraform apply" main.tf; fi

# Same name means same URL, so only the creation time tells the runner's DLQ from a new one.
url=$(aws sqs get-queue-url --queue-name "$dlq" --query QueueUrl --output text 2>/dev/null) &&
  now=$(aws sqs get-queue-attributes --queue-url "$url" --attribute-names CreatedTimestamp --query Attributes.CreatedTimestamp --output text 2>/dev/null) || now=
if [ -n "$now" ] && [ "$now" = "$(cat /var/lab/dlq-created 2>/dev/null)" ]; then r dlq-kept "The DLQ is the one the runner created" true
elif [ -z "$now" ]; then r dlq-kept "The DLQ is the one the runner created" false "$dlq does not exist. Press Reset to start again"
else r dlq-kept "The DLQ is the one the runner created" false "$dlq was deleted and created again: import the existing one instead. Press Reset to start again" main.tf; fi

# The same state, not a replacement: terraform state push -force, or a deleted state, would carry a new lineage.
lineage=$(aws s3 cp "s3://$TF_VAR_state_bucket/$key" - 2>/dev/null | jq -r '.lineage // empty' 2>/dev/null)
if [ -n "$lineage" ] && [ "$lineage" = "$(cat /var/lab/lineage 2>/dev/null)" ]; then r same-state "The remote state is the original one, with its lineage" true
else r same-state "The remote state is the original one, with its lineage" false "s3://$TF_VAR_state_bucket/$key ${lineage:+has a new lineage}${lineage:-is gone}: the state was replaced. Press Reset, and fix it with force-unlock and import instead"; fi

code=$(tf_plan_locked_code)
case "$code" in
  0) r clean-plan "terraform plan, with the S3 lock, has nothing to change" true ;;
  2) r clean-plan "terraform plan, with the S3 lock, has nothing to change" false "the plan still has changes: read it, then terraform apply" main.tf ;;
  *) if grep -q 'Error acquiring the state lock' /tmp/plan.log; then r clean-plan "terraform plan, with the S3 lock, has nothing to change" false "terraform plan cannot take the lock: the state is still locked"
     else tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan, with the S3 lock, has nothing to change" false "terraform plan failed: see the log" main.tf; fi ;;
esac
exit 0
