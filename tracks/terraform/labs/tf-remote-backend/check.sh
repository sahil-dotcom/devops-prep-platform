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
at="s3://$TF_VAR_state_bucket/$key"
aws s3 cp "$at" /tmp/remote.tfstate --quiet 2>/dev/null || rm -f /tmp/remote.tfstate

if [ -s /tmp/remote.tfstate ]; then r remote-state "State is in the state bucket, at this Attempt's key" true
else r remote-state "State is in the state bucket, at this Attempt's key" false "nothing at $at: write the s3 backend in backend.tf, then terraform init -migrate-state" backend.tf; fi

# Migrated, not started afresh: an empty new backend holds neither resource. Not the lineage: Terraform 1.17.3's init -migrate-state
# gives the S3 copy a new lineage (measured 2026-12-18).
managed='[.resources[]? | select(.mode == "managed") | "\(.type).\(.name)"] | sort | join(" ")'
if [ "$(jq -r "$managed" /tmp/remote.tfstate 2>/dev/null)" = "aws_sqs_queue.jobs aws_ssm_parameter.endpoint" ]; then r resources "The remote state holds the queue and the parameter" true
else r resources "The remote state holds the queue and the parameter" false "the remote state should hold exactly aws_sqs_queue.jobs and aws_ssm_parameter.endpoint: migrate the local state with terraform init -migrate-state, not -reconfigure" backend.tf; fi

if grep -qs '^[^#]*backend *"s3"' backend.tf && grep -qs '^[^#]*use_lockfile *= *true' backend.tf && ! grep -qs '^[^#]*dynamodb_table' backend.tf; then
  r lockfile-config "backend.tf uses the s3 backend with use_lockfile = true, and no DynamoDB table" true
else r lockfile-config "backend.tf uses the s3 backend with use_lockfile = true, and no DynamoDB table" false "backend.tf needs backend \\\"s3\\\" with use_lockfile = true, and no dynamodb_table" backend.tf; fi

# A stale local copy is a second source of truth: someone could apply from it.
left=$(find /lab -name terraform.tfstate -not -path '*/.terraform/*' -exec sh -c 'jq -e "[.resources[]? | select(.mode == \"managed\")] | length > 0" "$1" >/dev/null 2>&1 && echo "$1"' _ {} \;)
if [ -z "$left" ]; then r local-gone "No local state file still holds the resources" true
else r local-gone "No local state file still holds the resources" false "$(echo "$left" | tr '\n' ' ')still holds them: once terraform state list reads them from S3, delete it and terraform.tfstate.backup"; fi

code=$(tf_plan_locked_code)
case "$code" in
  0) r clean-plan "terraform plan, with the S3 lock, has nothing to change" true ;;
  2) r clean-plan "terraform plan, with the S3 lock, has nothing to change" false "the plan has changes: the state it reads is not the one that made the resources" backend.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan, with the S3 lock, has nothing to change" false "terraform plan failed: see the log. After changing backend.tf, run terraform init" backend.tf ;;
esac
exit 0
