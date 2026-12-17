#!/bin/sh
# Self-test only: after the solution/ overlay (versions.tf), do what the Learner does in the terminal.
set -e
terraform init -input=false
terraform providers lock -platform=linux_amd64 -platform=darwin_arm64 hashicorp/random
