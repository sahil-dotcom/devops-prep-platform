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
addrs=$(state_json | jq -r '.values.root_module.resources[]? | select(.type == "aws_sqs_queue") | .address')
name_at() { state_json | jq -r --arg n "$1" '[.values.root_module.resources[]? | select(.type == "aws_sqs_queue" and .values.name == $n)][0].address // empty'; }

if echo "$addrs" | grep -qx 'aws_sqs_queue.q\["orders"\]' && echo "$addrs" | grep -qx 'aws_sqs_queue.q\["refunds"\]' && ! echo "$addrs" | grep -q '^aws_sqs_queue\.q\[[0-9]'; then
  r for-each 'State has aws_sqs_queue.q[\"orders\"] and q[\"refunds\"], and no count addresses' true
else
  shown=$(echo "$addrs" | tr '\n' ' ' | tr -d '"\\')
  r for-each 'State has aws_sqs_queue.q[\"orders\"] and q[\"refunds\"], and no count addresses' false "state has: ${shown:-no queues}. Use for_each over the names, with moved blocks, then terraform apply" main.tf
fi

# Same name means same URL, so only the creation time tells the original queue from a new one.
same=true; why=
for q in orders refunds; do
  url=$(aws sqs get-queue-url --queue-name "tftrack-$q-$suffix" --query QueueUrl --output text 2>/dev/null) &&
    now=$(aws sqs get-queue-attributes --queue-url "$url" --attribute-names CreatedTimestamp --query Attributes.CreatedTimestamp --output text 2>/dev/null) || now=
  if [ -z "$now" ]; then same=false; why="${why}tftrack-$q-$suffix does not exist. "
  elif [ "$now" != "$(cat "/var/lab/created-$q" 2>/dev/null)" ]; then same=false; why="${why}tftrack-$q-$suffix was deleted and created again. "
  fi
done
if $same; then r same-queues "The orders and refunds queues are the original ones" true
else r same-queues "The orders and refunds queues are the original ones" false "${why}Press Reset to start again, and plan before you apply" main.tf; fi

# SQS can answer for a deleted queue for up to 60 s, so state decides; AWS gets the retry window to agree.
p="tftrack-payments-$suffix"
if [ -n "$(name_at "$p")" ]; then r payments-gone "The payments queue is deleted" false "$p is still in state as $(name_at "$p" | tr -d '"\\'): take payments out of main.tf, then terraform apply" main.tf
elif ! retry sh -c "! aws sqs get-queue-url --queue-name $p"; then r payments-gone "The payments queue is deleted" false "$p is out of state but still in AWS: it was removed from state, not destroyed. Press Reset to start again" main.tf
else r payments-gone "The payments queue is deleted" true; fi

code=$(tf_plan_code)
case "$code" in
  0) r clean-plan "terraform plan has nothing to change" true ;;
  2) r clean-plan "terraform plan has nothing to change" false "the plan still has changes: read it, then terraform apply" main.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan has nothing to change" false "terraform plan failed: see the log" main.tf ;;
esac
exit 0
