#!/bin/sh
# Exits 0 but "leaves" a resource: the test's fake GetResources reads /lab/leaked.
echo "arn:aws:s3:::tftrack-leak-$TF_VAR_attempt" > leaked
