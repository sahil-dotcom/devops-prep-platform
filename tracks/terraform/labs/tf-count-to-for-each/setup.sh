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
# The three queues, as the team applied them with count. Not again once the Learner has them in state, with count or with for_each:
# the starting main.tf would undo their refactor.
if ! terraform state list 2>/dev/null | grep -q '^aws_sqs_queue\.q\["' &&
   [ "$(terraform state list 2>/dev/null | grep -c '^aws_sqs_queue\.q\[[0-9]\]$')" != 3 ]; then
  terraform apply -auto-approve -input=false >/dev/null
fi
# Each kept queue's creation time, which a queue recreated under the same name (and the same URL) would not share.
# shortcut: on a rebuilt sandbox the times are read again, so a queue the Learner recreated before leaving counts as original; keep them in state if that matters.
mkdir -p /var/lab
for q in orders refunds; do
  [ -s "/var/lab/created-$q" ] && continue
  url=$(aws sqs get-queue-url --queue-name "tftrack-$q-$suffix" --query QueueUrl --output text)
  aws sqs get-queue-attributes --queue-url "$url" --attribute-names CreatedTimestamp --query Attributes.CreatedTimestamp --output text > "/var/lab/created-$q"
done
echo "Applied with count: tftrack-orders-$suffix, tftrack-payments-$suffix and tftrack-refunds-$suffix."
