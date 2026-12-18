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
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
b="tftrack-logs-$suffix-$TF_VAR_account_id-$AWS_REGION-an"
q="tftrack-jobs-$suffix"
# Apply, then the incident's hand changes, only while state lacks either resource: the starting main.tf would undo the Learner's work,
# and the drift would undo their fix. shortcut: a setup cut off between the apply and the drift leaves no drift; Reset fixes it.
if [ "$(terraform state list 2>/dev/null | grep -cx 'aws_s3_bucket.logs\|aws_sqs_queue.jobs')" != 2 ]; then
  terraform apply -auto-approve -input=false >/dev/null
  # Tags replace the whole set: retention goes, debug comes. Track and AttemptId stay, so the startup sweep still finds the bucket.
  aws s3api put-bucket-tagging --bucket "$b" --tagging "TagSet=[{Key=debug,Value=true},{Key=Track,Value=terraform},{Key=AttemptId,Value=$TF_VAR_attempt}]"
  url=$(aws sqs get-queue-url --queue-name "$q" --query QueueUrl --output text)
  aws sqs set-queue-attributes --queue-url "$url" --attributes MessageRetentionPeriod=1209600
fi
echo "Applied s3://$b and the queue $q, then changed both by hand."
