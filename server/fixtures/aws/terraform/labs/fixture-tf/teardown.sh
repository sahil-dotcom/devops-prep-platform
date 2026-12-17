#!/bin/sh
# Prints what it saw and fails when main.tf asks it to: its log is shown only on failure, so that is how the tests see it ran.
echo "teardown ran: attempt=$TF_VAR_attempt automation=$TF_IN_AUTOMATION $(grep aws_access_key_id /root/.aws/credentials)"
! grep -q fail-teardown main.tf
