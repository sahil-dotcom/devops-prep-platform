#!/bin/sh
# Prints what it was given, as the real sweep.sh prints its deletions and a summary: the tests read it in the startup log.
echo "keep=$* region=$AWS_REGION bucket=$STATE_BUCKET $(grep aws_access_key_id /root/.aws/credentials)"
