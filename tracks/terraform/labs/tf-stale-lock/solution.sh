#!/bin/sh
# Self-test only: after the solution/ overlay, do what the Learner does in the terminal.
set -e -o pipefail
# The lock's ID is in the lock file, as terraform plan's error shows it. Its holder, the runner, is gone.
id=$(aws s3 cp "s3://$TF_VAR_state_bucket/attempts/$TF_VAR_attempt/terraform.tfstate.tflock" - | jq -r .ID)
terraform force-unlock -force "$id"
terraform apply -auto-approve -input=false
