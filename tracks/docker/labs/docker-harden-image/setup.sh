#!/bin/sh
# Pull both bases (python:3.12 is about 1.6 GB), and write a fresh token: the check looks for its exact value.
set -e
docker pull -q python:3.12
docker pull -q python:3.12-slim
echo "tok_$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')" > /lab/index-token.txt
