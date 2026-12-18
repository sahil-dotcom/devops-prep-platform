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

# The five ids below, on every run. The password is kept in a shell variable and only ever compared: never printed.
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
name="/tftrack/$suffix/db_password"
value=$(aws ssm get-parameter --name "$name" --with-decryption --query Parameter.Value --output text 2>/dev/null) || value=

if [ -n "$value" ]; then r param-set "The SSM parameter holds a password" true
else r param-set "The SSM parameter holds a password" false "$name has no value, or does not exist: the parameter must still get a generated password" main.tf; fi

# With no value there is nothing to look for, so these fail too.
terraform state pull >/tmp/pulled.tfstate 2>/dev/null || : >/tmp/pulled.tfstate
if [ -n "$value" ] && [ -s /tmp/pulled.tfstate ] && ! grep -qF "$value" /tmp/pulled.tfstate; then r not-in-state "The password is nowhere in state" true
else r not-in-state "The password is nowhere in state" false "terraform state pull still contains the password: generate it with an ephemeral resource, and send it with a write-only argument" main.tf; fi
rm -f /tmp/pulled.tfstate

if [ -n "$value" ] && ! terraform output -json 2>/dev/null | grep -qF "$value"; then r not-in-outputs "No output exposes the password" true
else r not-in-outputs "No output exposes the password" false "terraform output -json shows the password: sensitive = true only hides it on screen. Remove that output" outputs.tf; fi

leaked=$(aws s3 cp "s3://$TF_VAR_state_bucket/attempts/$TF_VAR_attempt/leaked.sha256" - 2>/dev/null)
if [ -n "$value" ] && [ -n "$leaked" ] && [ "$(printf %s "$value" | sha256sum | cut -d' ' -f1)" != "$leaked" ]; then r rotated "The leaked password is no longer the one in use" true
else r rotated "The leaked password is no longer the one in use" false "the parameter still holds the password that leaked into state: anyone with an old copy of state has it. Give it a new value" main.tf; fi

code=$(tf_plan_code)
case "$code" in
  0) r clean-plan "terraform plan has nothing to change" true ;;
  2) r clean-plan "terraform plan has nothing to change" false "the plan still has changes: read it, then terraform apply" main.tf ;;
  *) tail -n 30 /tmp/plan.log >&2; r clean-plan "terraform plan has nothing to change" false "terraform plan failed: see the log" main.tf ;;
esac
exit 0
