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
# The state bucket exists: the app opens this Lab only then. State is this Attempt's key in it, locked with S3's lock file.
key="attempts/$TF_VAR_attempt/terraform.tfstate"
terraform init -input=false -backend-config="bucket=$TF_VAR_state_bucket" -backend-config="key=$key"
# The suffix comes back from state on a rebuild, so names stay the same; with no state it is new, so a Reset never reuses a name.
if [ ! -f terraform.auto.tfvars ]; then
  suffix=$(terraform output -raw suffix 2>/dev/null || true)
  [ -n "$suffix" ] || suffix="$TF_VAR_attempt-$(od -An -N2 -tx1 /dev/urandom | tr -d ' \n')"
  echo "suffix = \"$suffix\"" > terraform.auto.tfvars
fi
suffix=$(sed -n 's/^suffix *= *"\(.*\)"/\1/p' terraform.auto.tfvars)
dlq="tftrack-billing-dlq-$suffix"
# The break, only in the run that first applies: once billing is in state the Learner may have cleared the lock, and a new one would undo that.
# shortcut: a setup cut off after the apply leaves no lock or no DLQ, and reruns do not add them; Reset starts again.
if ! terraform state list 2>/dev/null | grep -qx aws_sqs_queue.billing; then
  # 1. What CI applied last week: the billing queue alone. A copy of the project with only that queue, on the same state.
  # .terraform is linked, not copied: /tmp is in memory, and the unpacked AWS provider (about 780 MB) would fill the sandbox's 1 GB.
  mkdir -p /tmp/before
  cp -a .terraform.lock.hcl backend.tf provider.tf versions.tf terraform.auto.tfvars /tmp/before/
  ln -sfn /lab/.terraform /tmp/before/.terraform
  printf 'resource "aws_sqs_queue" "billing" {\n  name = "tftrack-billing-%s"\n}\n' "$suffix" > /tmp/before/main.tf
  terraform -chdir=/tmp/before apply -auto-approve -input=false >/dev/null
  # 2. Today's run created the DLQ, then died before it wrote state. Tagged as the provider would tag it, so the sweep finds it.
  aws sqs create-queue --queue-name "$dlq" --tags "Track=terraform,AttemptId=$TF_VAR_attempt" >/dev/null
  # 3. ... while it held the lock. terraform apply takes the lock before it plans, and keeps it while it waits for approval:
  # kill it there, and its lock file stays. (terraform console takes no lock with this backend in Terraform 1.17.3: ticket 12.)
  # Its input is a FIFO held open by this script, so it waits at the prompt instead of reading end of file.
  rm -f /tmp/apply.in && mkfifo /tmp/apply.in
  terraform apply -input=true </tmp/apply.in >/dev/null 2>&1 &
  pid=$!
  exec 3>/tmp/apply.in
  for _ in $(seq 60); do aws s3api head-object --bucket "$TF_VAR_state_bucket" --key "$key.tflock" >/dev/null 2>&1 && break; sleep 1; done
  kill -9 "$pid"
  exec 3>&-
  pkill -9 -f terraform-provider || true # the dead run's provider plugins
  aws s3api head-object --bucket "$TF_VAR_state_bucket" --key "$key.tflock" >/dev/null || { echo "terraform apply took no lock"; exit 1; }
fi
# What the check compares against: the DLQ the runner made, and the state's lineage.
# shortcut: on a rebuilt sandbox they are read again, so a DLQ recreated before leaving counts as original.
mkdir -p /var/lab
if [ ! -s /var/lab/dlq-created ]; then
  url=$(aws sqs get-queue-url --queue-name "$dlq" --query QueueUrl --output text)
  aws sqs get-queue-attributes --queue-url "$url" --attribute-names CreatedTimestamp --query Attributes.CreatedTimestamp --output text > /var/lab/dlq-created
fi
[ -s /var/lab/lineage ] || aws s3 cp "s3://$TF_VAR_state_bucket/$key" - | jq -r .lineage > /var/lab/lineage
echo "State: s3://$TF_VAR_state_bucket/$key. The runner was killed while it held the lock."
