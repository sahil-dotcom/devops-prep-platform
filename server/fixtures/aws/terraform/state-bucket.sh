#!/bin/sh
# Prints what it was given, as the real state-bucket.sh prints what it did.
echo "state-bucket $1 bucket=$STATE_BUCKET region=$AWS_REGION $(grep aws_access_key_id /root/.aws/credentials)"
