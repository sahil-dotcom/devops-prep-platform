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
b="tftrack-shared-$suffix-$TF_VAR_account_id-$AWS_REGION-an"
# The stack as your team applied it. Not again once the queue is in state: the starting main.tf would bring the handed-off bucket back.
if ! terraform state list 2>/dev/null | grep -qx aws_sqs_queue.events; then
  terraform apply -auto-approve -input=false >/dev/null
fi
# The platform team's data, which must survive the hand-off. Not into a bucket the Learner has since deleted: the check reports that.
if aws s3api head-bucket --bucket "$b" >/dev/null 2>&1 && ! aws s3api head-object --bucket "$b" --key keep.txt >/dev/null 2>&1; then
  echo "owned by the platform team" | aws s3 cp - "s3://$b/keep.txt" >/dev/null
fi
# The queue's creation time, which a queue recreated under the same name (and the same URL) would not share.
# shortcut: on a rebuilt sandbox it is read again, so a queue recreated before leaving counts as original; keep it in state if that matters.
mkdir -p /var/lab
if [ ! -s /var/lab/created-events ]; then
  url=$(aws sqs get-queue-url --queue-name "tftrack-events-$suffix" --query QueueUrl --output text)
  aws sqs get-queue-attributes --queue-url "$url" --attribute-names CreatedTimestamp --query Attributes.CreatedTimestamp --output text > /var/lab/created-events
fi
echo "Applied: the queue tftrack-events-$suffix and the bucket $b, with keep.txt."
