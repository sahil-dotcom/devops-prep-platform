#!/bin/sh
# Shared Terraform Lab setup, copied from tracks/terraform/lab-template. Local state: a plain `terraform init`.
# Idempotent: it reruns on Reset, on Retry and when the Learner returns, with the saved terraform.tfstate already put back.
set -e
# AWS first, so no internet or a refused role fails here with its reason instead of deep inside terraform.
if ! aws sts get-caller-identity --output text >/dev/null 2>/tmp/sts.log; then
  echo "Cannot reach AWS with the Lab role's credentials. Check this machine's internet connection, then press Retry."
  cat /tmp/sts.log
  exit 1
fi
# This Lab only: the lock file holds random 3.6.3, which the sandbox's mirror lacks (it has the pinned 3.9.1), so add it from the registry.
if [ ! -f /usr/local/share/terraform/mirror/registry.terraform.io/hashicorp/random/3.6.3.json ]; then
  mkdir -p /tmp/random-3.6.3
  printf 'terraform {\n  required_providers {\n    random = { source = "hashicorp/random", version = "3.6.3" }\n  }\n}\n' >/tmp/random-3.6.3/versions.tf
  (cd /tmp/random-3.6.3 && terraform providers mirror /usr/local/share/terraform/mirror >/dev/null)
  rm -rf /tmp/random-3.6.3
fi
terraform init -input=false
# The suffix comes back from state on a rebuild, so names stay the same; with no state it is new, so a Reset never reuses a name.
if [ ! -f terraform.auto.tfvars ]; then
  suffix=$(terraform output -raw suffix 2>/dev/null || true)
  [ -n "$suffix" ] || suffix="$TF_VAR_attempt-$(od -An -N2 -tx1 /dev/urandom | tr -d ' \n')"
  echo "suffix = \"$suffix\"" > terraform.auto.tfvars
fi
