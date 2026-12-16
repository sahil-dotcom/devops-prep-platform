#!/bin/sh
# Passes when the check sees the script environment and the credentials file.
ok=false
[ "$TF_IN_AUTOMATION" = 1 ] && [ -n "$TF_VAR_attempt" ] && [ -f /root/.aws/credentials ] && ok=true
echo "{\"id\":\"env\",\"title\":\"the check has AWS credentials and the script environment\",\"pass\":$ok}"
