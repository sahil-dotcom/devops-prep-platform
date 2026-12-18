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

# The four ids below, on every run. No AWS resources: everything here is versions.tf and the lock file.
# The random provider's block of the lock file.
random_lock() { sed -n '/^provider "registry.terraform.io\/hashicorp\/random"/,/^}/p' .terraform.lock.hcl 2>/dev/null; }

# Terraform's own reading of the constraint, so the layout of versions.tf does not matter.
constraint=$(terraform providers -no-color 2>/dev/null | sed -n 's/.*provider\[registry.terraform.io\/hashicorp\/random\] *//p' | head -n 1)
if [ "$constraint" = "~> 3.6" ]; then r constraint "versions.tf pins hashicorp/random to ~> 3.6" true
else r constraint "versions.tf pins hashicorp/random to ~> 3.6" false "the constraint for hashicorp/random is ${constraint:-missing}: use ~> 3.6, which allows 3.6 and later 3.x releases, but never 4.0" versions.tf; fi

version=$(random_lock | sed -n 's/^ *version *= *"\(.*\)"/\1/p')
minor=$(echo "$version" | sed -n 's/^3\.\([0-9]*\)\..*/\1/p')
# init rewrites the constraints line, so it shows the lock file was made from the new versions.tf.
locked=$(random_lock | sed -n 's/^ *constraints *= *"\(.*\)"/\1/p')
# 3.6.x: the version locked before, kept. init -upgrade, or a deleted lock file, would take the newest 3.x.
if [ "$minor" = 6 ] && [ "$locked" = "~> 3.6" ]; then r lockfile "The lock file records ~> 3.6 and keeps hashicorp/random 3.6.x" true
else r lockfile "The lock file records ~> 3.6 and keeps hashicorp/random 3.6.x" false "the lock file records hashicorp/random ${version:-nowhere} for the constraint ${locked:-none}: run terraform init after changing versions.tf, without -upgrade, so it keeps 3.6.x" .terraform.lock.hcl; fi

# CI's view: a fresh checkout, nothing installed, and a lock file it may not change.
ci=/tmp/ci && rm -rf "$ci" && mkdir -p "$ci" && cp ./*.tf .terraform.lock.hcl "$ci"/ 2>/dev/null
if (cd "$ci" && terraform init -lockfile=readonly -input=false -no-color >/tmp/ci-init.log 2>&1); then
  r readonly-init "terraform init -lockfile=readonly succeeds on a fresh copy" true
else
  tail -n 30 /tmp/ci-init.log >&2
  r readonly-init "terraform init -lockfile=readonly succeeds on a fresh copy" false "init -lockfile=readonly fails: the lock file does not match versions.tf. Run terraform init, and see the log" .terraform.lock.hcl
fi

# Both platforms are in when locking them again adds no checksum. providers lock fetches them from the registry.
before=$(random_lock | grep -o '"[hz][h1]*:[^"]*"' | sort)
if (cd "$ci" && terraform providers lock -platform=linux_amd64 -platform=darwin_arm64 -no-color hashicorp/random >/tmp/ci-lock.log 2>&1); then
  after=$(cd "$ci" && random_lock | grep -o '"[hz][h1]*:[^"]*"' | sort)
  if [ -n "$before" ] && [ "$before" = "$after" ]; then r platforms "The lock file has hashicorp/random checksums for linux_amd64 and darwin_arm64" true
  else r platforms "The lock file has hashicorp/random checksums for linux_amd64 and darwin_arm64" false "the lock file has $(echo "$before" | grep -c .) checksums for hashicorp/random, and locking for linux_amd64 and darwin_arm64 gives $(echo "$after" | grep -c .): use terraform providers lock -platform=..." .terraform.lock.hcl; fi
else
  tail -n 30 /tmp/ci-lock.log >&2
  r platforms "The lock file has hashicorp/random checksums for linux_amd64 and darwin_arm64" false "terraform providers lock failed (it needs the internet): see the log" .terraform.lock.hcl
fi
exit 0
