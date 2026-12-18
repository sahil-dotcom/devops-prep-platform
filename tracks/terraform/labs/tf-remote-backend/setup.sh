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
terraform init -input=false
# The suffix comes back from state on a rebuild, so names stay the same; with no state it is new, so a Reset never reuses a name.
if [ ! -f terraform.auto.tfvars ]; then
  suffix=$(terraform output -raw suffix 2>/dev/null || true)
  [ -n "$suffix" ] || suffix="$TF_VAR_attempt-$(od -An -N2 -tx1 /dev/urandom | tr -d ' \n')"
  echo "suffix = \"$suffix\"" > terraform.auto.tfvars
fi
# The state bucket exists: the app opens this Lab only then. The Learner moves state to this key.
key="attempts/$TF_VAR_attempt/terraform.tfstate"
if aws s3 cp "s3://$TF_VAR_state_bucket/$key" /tmp/remote.tfstate --quiet 2>/dev/null; then
  # Migrated before this sandbox was rebuilt: the suffix comes from S3, and the Learner's backend.tf arrives after setup.
  echo "suffix = \"$(jq -r .outputs.suffix.value /tmp/remote.tfstate)\"" > terraform.auto.tfvars
  echo "This Attempt's state is in s3://$TF_VAR_state_bucket/$key. Run terraform init to connect to it again."
  exit 0
fi
# The project as the team runs it today, on local state. Not again once state has both: it is the same configuration.
if [ "$(terraform state list 2>/dev/null | grep -cx 'aws_sqs_queue.jobs\|aws_ssm_parameter.endpoint')" != 2 ]; then
  terraform apply -auto-approve -input=false >/dev/null
fi
echo "Applied on local state. Move it to s3://$TF_VAR_state_bucket/$key."
