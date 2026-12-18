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
# The state bucket exists: the app opens this Lab only then. State is this Attempt's key in it.
key="attempts/$TF_VAR_attempt/terraform.tfstate"
terraform init -input=false -backend-config="bucket=$TF_VAR_state_bucket" -backend-config="key=$key"
# The suffix comes back from state on a rebuild, so names stay the same; with no state it is new, so a Reset never reuses a name.
if [ ! -f terraform.auto.tfvars ]; then
  suffix=$(terraform output -raw suffix 2>/dev/null || true)
  [ -n "$suffix" ] || suffix="$TF_VAR_attempt-$(od -An -N2 -tx1 /dev/urandom | tr -d ' \n')"
  echo "suffix = \"$suffix\"" > terraform.auto.tfvars
fi
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
# The project as the team runs it, password in state. Not again once the parameter is in state: the starting files would undo the fix.
if ! terraform state list 2>/dev/null | grep -qx aws_ssm_parameter.db_password; then
  terraform apply -auto-approve -input=false >/dev/null
fi
# The leaked value's hash, so the check can tell it was rotated. Beside the state, so a rebuilt sandbox keeps the first one; never the value.
if ! aws s3api head-object --bucket "$TF_VAR_state_bucket" --key "attempts/$TF_VAR_attempt/leaked.sha256" >/dev/null 2>&1; then
  aws ssm get-parameter --name "/tftrack/$suffix/db_password" --with-decryption --query Parameter.Value --output text | tr -d '\n' | sha256sum | cut -d' ' -f1 |
    aws s3 cp - "s3://$TF_VAR_state_bucket/attempts/$TF_VAR_attempt/leaked.sha256" >/dev/null
fi
echo "Applied: the parameter /tftrack/$suffix/db_password. State: s3://$TF_VAR_state_bucket/$key."
