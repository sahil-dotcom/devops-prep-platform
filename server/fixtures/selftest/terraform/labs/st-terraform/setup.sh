#!/bin/sh
set -e
terraform version
aws --version
jq --version
terraform init -input=false
