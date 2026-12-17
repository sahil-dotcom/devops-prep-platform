#!/bin/sh
# Shared Terraform Lab teardown, copied from tracks/terraform/lab-template: destroy everything in the local state.
# Succeeds when nothing exists. A Lab with a state bucket also deletes its state objects; one that makes resources outside state deletes them by tag.
set -e
if [ ! -s terraform.tfstate ] || [ "$(jq '.resources | length' terraform.tfstate)" = 0 ]; then
  echo "Nothing in state to destroy."
  exit 0
fi
terraform destroy -auto-approve -input=false
