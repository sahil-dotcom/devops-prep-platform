#!/bin/sh
# Shared Terraform Lab teardown, copied from tracks/terraform/lab-template: destroy everything in the local state.
# Succeeds when nothing exists. A Lab with a state bucket also deletes its state objects; one that makes resources outside state deletes them by tag.
# prevent_destroy makes terraform destroy fail on the table, on purpose. So the table goes first, with the AWS CLI: every table tagged with
# this Attempt, and every table in state (GetResources can miss one made seconds ago). Then it leaves state, and destroy does the rest.
set -e -o pipefail
tables=$(aws resourcegroupstaggingapi get-resources --resource-type-filters dynamodb:table --tag-filters "Key=AttemptId,Values=$TF_VAR_attempt" \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | sed -n 's|^arn:aws:dynamodb:.*:table/||p')
[ -s terraform.tfstate ] && tables="$tables $(jq -r '.resources[]? | select(.type == "aws_dynamodb_table") | .instances[].attributes.name' terraform.tfstate)"
for t in $(echo $tables | tr ' ' '\n' | sort -u); do
  aws dynamodb delete-table --table-name "$t" >/dev/null 2>&1 || continue # already gone
  aws dynamodb wait table-not-exists --table-name "$t"
  echo "deleted the table $t"
done
if [ -s terraform.tfstate ]; then
  for a in $(jq -r '.resources[]? | select(.type == "aws_dynamodb_table" and .mode == "managed") | (.module // "" | if . == "" then "" else . + "." end) + .type + "." + .name' terraform.tfstate); do
    terraform state rm -lock=false "$a" >/dev/null
  done
fi
if [ ! -s terraform.tfstate ] || [ "$(jq '.resources | length' terraform.tfstate)" = 0 ]; then
  echo "Nothing in state to destroy."
  exit 0
fi
terraform destroy -auto-approve -input=false
