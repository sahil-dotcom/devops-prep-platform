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
# Keep the suffix in state from the start: nothing else is in state until the Learner imports, and a new suffix would mean a second bucket.
[ -s terraform.tfstate ] || terraform apply -auto-approve -input=false >/dev/null
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
b="tftrack-legacy-$suffix-$TF_VAR_account_id-$AWS_REGION-an"
# The hand-made bucket, as a colleague made it with the AWS CLI. marker.txt goes last, so a setup cut short finishes on the next run.
if ! aws s3api head-object --bucket "$b" --key marker.txt >/dev/null 2>&1; then
  aws s3api head-bucket --bucket "$b" >/dev/null 2>&1 || aws s3api create-bucket --bucket "$b" --bucket-namespace account-regional >/dev/null
  aws s3api put-bucket-versioning --bucket "$b" --versioning-configuration Status=Enabled
  # Track and AttemptId by hand, as the provider would add them, so the startup sweep finds the bucket if the Learner never adopts it.
  aws s3api put-bucket-tagging --bucket "$b" --tagging "TagSet=[{Key=team,Value=finance},{Key=env,Value=prod},{Key=Track,Value=terraform},{Key=AttemptId,Value=$TF_VAR_attempt}]"
  echo "made by hand, before Terraform" | aws s3 cp - "s3://$b/marker.txt" >/dev/null
fi
echo "The bucket to adopt: $b"
