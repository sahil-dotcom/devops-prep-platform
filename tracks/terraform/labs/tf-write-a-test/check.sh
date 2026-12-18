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
f=tests/bucket.tftest.hcl
# Keeps only the plan runs of every test file in $1: a mutant is caught without creating anything in AWS.
plan_runs_only() {
  for t in "$1"/tests/*.tftest.hcl; do
    awk '/^run /{b = $0 "\n"; inrun = 1; plan = 0; next}
      inrun {b = b $0 "\n"; if ($0 ~ /^[^#]*command *= *plan/) plan = 1; if ($0 ~ /^}/) {if (plan) printf "%s", b; inrun = 0}; next}
      {print}' "$t" > "$t.new" && mv "$t.new" "$t"
  done
}
# A copy of /lab with one bug in the module (sed script $1 on modules/bucket/$2): its plan runs must fail.
caught() {
  rm -rf /tmp/mut && cp -a /lab /tmp/mut && sed -i "$1" "/tmp/mut/modules/bucket/$2" && plan_runs_only /tmp/mut || return 1
  ! terraform -chdir=/tmp/mut test -no-color >/tmp/mut.log 2>&1
}

# A module block in a test file is installed by terraform init: on a rebuilt sandbox, setup's init ran before the test file came back.
terraform init -input=false >/dev/null 2>&1 || true
if terraform test -no-color >/tmp/test.log 2>&1; then r tests-pass "terraform test passes" true
else tail -n 30 /tmp/test.log >&2; r tests-pass "terraform test passes" false "terraform test failed: see the log" "$f"; fi

plans=$(grep -c '^[^#]*command *= *plan' "$f" 2>/dev/null); runs=$(grep -c '^run ' "$f" 2>/dev/null)
if [ "${plans:-0}" -ge 1 ] && grep -qs '^[^#]*expect_failures' "$f" && [ "${runs:-0}" -gt "${plans:-0}" ]; then
  r has-runs "The tests have a plan run, an expect_failures run and an apply run" true
else r has-runs "The tests have a plan run, an expect_failures run and an apply run" false "found ${runs:-0} run blocks, ${plans:-0} with command = plan: write a plan run, a run with expect_failures, and a run without command = plan, which applies" "$f"; fi

if caught '/validation {/,/^  }/d' variables.tf; then r catches-validation "The plan runs fail when the module stops checking the name" true
else r catches-validation "The plan runs fail when the module stops checking the name" false "with the validation block deleted from modules/bucket/variables.tf, your plan runs still pass: plan a bad name with expect_failures = [var.name]" "$f"; fi

if caught 's/status = "Enabled"/status = "Suspended"/' main.tf; then r catches-versioning "The plan runs fail when the module stops enabling versioning" true
else r catches-versioning "The plan runs fail when the module stops enabling versioning" false "with versioning Suspended in modules/bucket/main.tf, your plan runs still pass: assert on aws_s3_bucket_versioning.this in a plan run" "$f"; fi
rm -rf /tmp/mut

# The test's bucket carries this Attempt's tags: the provider reads TF_AWS_DEFAULT_TAGS_* under terraform test too.
buckets() { aws resourcegroupstaggingapi get-resources --resource-type-filters s3 --tag-filters "Key=AttemptId,Values=$TF_VAR_attempt" --query 'ResourceTagMappingList[].ResourceARN' --output text; }
none_left() { [ -z "$(buckets | tr -d 'None \t\n')" ]; }
# A deleted bucket can be listed for a few seconds.
if retry none_left; then r cleaned-up "No bucket from the tests is left in AWS" true
else r cleaned-up "No bucket from the tests is left in AWS" false "still in AWS: $(buckets | tr '\t' ' '). An apply run's resources are destroyed when the test file finishes: run terraform test to the end"; fi
exit 0
