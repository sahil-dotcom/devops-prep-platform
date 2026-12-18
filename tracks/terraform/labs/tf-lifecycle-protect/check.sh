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

# The four ids below, on every run. The plans read only the configuration and state (-refresh=false), except the last one.
terraform plan -destroy -lock=false -refresh=false -input=false -no-color >/tmp/destroy.log 2>&1; code=$?
if [ "$code" = 1 ] && grep -q 'aws_dynamodb_table.orders has lifecycle.prevent_destroy set' /tmp/destroy.log; then
  r prevent-destroy "A destroy plan is refused because of the table" true
elif [ "$code" = 1 ]; then tail -n 30 /tmp/destroy.log >&2; r prevent-destroy "A destroy plan is refused because of the table" false "terraform plan -destroy failed, but not because of the table's prevent_destroy: see the log" main.tf
else r prevent-destroy "A destroy plan is refused because of the table" false "terraform plan -destroy would destroy the table: give aws_dynamodb_table.orders a lifecycle block with prevent_destroy = true" main.tf; fi

# The next release's plan: a new queue name forces a replacement. It is only planned, so nothing is created.
if terraform plan -lock=false -refresh=false -input=false -var release=checkrun -out=/tmp/release.tfplan >/tmp/release.log 2>&1; then
  actions=$(terraform show -json /tmp/release.tfplan | jq -c '[.resource_changes[]? | {(.address): .change.actions}] | add // {}')
else tail -n 30 /tmp/release.log >&2; actions='{}'; fi
queue=$(echo "$actions" | jq -c '.["aws_sqs_queue.jobs"] // []') table=$(echo "$actions" | jq -c '.["aws_dynamodb_table.orders"] // []')
if [ "$queue" = '["create","delete"]' ]; then r create-first "A new release creates the new queue before it deletes the old one" true
elif [ "$queue" = '["delete","create"]' ]; then r create-first "A new release creates the new queue before it deletes the old one" false "with -var release=checkrun the plan deletes the old queue first, then creates the new one: workers would find no queue in between. Give aws_sqs_queue.jobs a lifecycle block with create_before_destroy = true" main.tf
elif [ "$actions" = '{}' ]; then r create-first "A new release creates the new queue before it deletes the old one" false "terraform plan -var release=checkrun failed: see the log" main.tf
else r create-first "A new release creates the new queue before it deletes the old one" false "with -var release=checkrun the plan does $queue to aws_sqs_queue.jobs, not create then delete" main.tf; fi

if [ "$table" = '["no-op"]' ]; then r table-untouched "A new release leaves the table alone" true
else r table-untouched "A new release leaves the table alone" false "with -var release=checkrun the plan does ${table} to aws_dynamodb_table.orders: it should not change" main.tf; fi

code=$(tf_plan_code)
case "$code" in
  0) r clean-plan "terraform plan has nothing to change" true ;;
  2) r clean-plan "terraform plan has nothing to change" false "the plan still has changes: read it, then terraform apply" main.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan has nothing to change" false "terraform plan failed: see the log" main.tf ;;
esac
exit 0
