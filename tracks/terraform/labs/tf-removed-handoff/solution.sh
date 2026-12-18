#!/bin/sh
# Self-test only: after the solution/ overlay, do what the Learner does in the terminal.
set -e
terraform apply -auto-approve -input=false
