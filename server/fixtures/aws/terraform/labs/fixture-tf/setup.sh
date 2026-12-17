#!/bin/sh
set -e
# Records what setup saw, for the test: the credentials file is written before setup runs, and saved state is put back before it.
{ echo "automation=$TF_IN_AUTOMATION attempt=$TF_VAR_attempt"; stat -c 'creds %a' /root/.aws/credentials; echo "state=$(cat /lab/terraform.tfstate 2>/dev/null)"; } > /lab/setup-saw
echo '# empty' > /lab/main.tf
