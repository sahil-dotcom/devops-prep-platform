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

# The five ids below, on every run. Nothing here applies: the Lab is fixed when the plan is right, not when it runs.
if fmt_out=$(terraform fmt -check -recursive 2>&1); then r fmt "terraform fmt -check passes" true
else r fmt "terraform fmt -check passes" false "not formatted: $(echo $fmt_out | tr -d '"\\'). Run terraform fmt" main.tf; fi

terraform validate -json -no-color >/tmp/validate.json 2>/dev/null
if [ "$(jq -r .valid /tmp/validate.json 2>/dev/null)" = true ]; then r valid "terraform validate passes" true
else
  # The first error, with its file and line, so the editor can point at it.
  jq -ec '[.diagnostics[]? | select(.severity == "error")][0] // {} | {id: "valid", title: "terraform validate passes", pass: false,
    message: ("\(.summary // "terraform validate failed"): \(.detail // "run terraform validate")" | gsub("\\s+"; " ")),
    file: (.range.filename // "main.tf"), line: (.range.start.line // 1)}' /tmp/validate.json 2>/dev/null \
    || r valid "terraform validate passes" false "terraform validate failed: run it in the terminal" main.tf
fi

code=$(tf_plan_code)
if [ "$code" = 2 ]; then
  r plans "terraform plan succeeds and has changes to make" true
  plan_json >/tmp/plan.json
  # What the plan does, as "action type name" per resource, sorted.
  got=$(jq -r '[.resource_changes[] | select(.change.actions != ["no-op"]) | "\(.change.actions | join("+")) \(.type) \(.change.after.name // "")"] | sort | join(", ")' /tmp/plan.json)
  suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
  want="create aws_dynamodb_table tftrack-orders-$suffix, create aws_sqs_queue tftrack-orders-jobs-$suffix"
  if [ "$got" = "$want" ]; then r same-intent "The plan creates exactly the queue and the table, with their names" true
  else r same-intent "The plan creates exactly the queue and the table, with their names" false "the plan would: $got. It should only create the table tftrack-orders-$suffix and the queue tftrack-orders-jobs-$suffix" main.tf; fi

  cap=$(jq -r '[.resource_changes[] | select(.type == "aws_dynamodb_table")][0].change.after // {} | "\(.billing_mode) \(.read_capacity) \(.write_capacity)"' /tmp/plan.json)
  if [ "$cap" = "PROVISIONED 1 1" ]; then r capacity "The table is PROVISIONED with 1 read and 1 write unit" true
  else r capacity "The table is PROVISIONED with 1 read and 1 write unit" false "the planned table has billing mode, read and write capacity: $cap. Keep PROVISIONED 1/1, which is free" main.tf; fi
else
  if [ "$code" = 0 ]; then
    r plans "terraform plan succeeds and has changes to make" false "the plan has nothing to create: this Lab never applies. Run terraform destroy, then Check" main.tf
  else
    tail -n 30 /tmp/plan.log >&2
    r plans "terraform plan succeeds and has changes to make" false "terraform plan failed: see the log" main.tf
  fi
  r same-intent "The plan creates exactly the queue and the table, with their names" false "not checked: no plan with changes"
  r capacity "The table is PROVISIONED with 1 read and 1 write unit" false "not checked: no plan with changes"
fi
exit 0
