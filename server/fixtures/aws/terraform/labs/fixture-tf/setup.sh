#!/bin/sh
set -e
# Records what setup saw, for the test: the credentials file is written before setup runs.
{ echo "automation=$TF_IN_AUTOMATION attempt=$TF_VAR_attempt"; stat -c 'creds %a' /root/.aws/credentials; } > /lab/setup-saw
echo '# empty' > /lab/main.tf
