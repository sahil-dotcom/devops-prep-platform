#!/bin/sh
# Self-test only: after the solution/ overlay, do what the Learner does in the terminal.
set -e
terraform init -migrate-state -force-copy -input=false \
  -backend-config="bucket=$TF_VAR_state_bucket" -backend-config="key=attempts/$TF_VAR_attempt/terraform.tfstate"
terraform state list
rm -f terraform.tfstate terraform.tfstate.backup
