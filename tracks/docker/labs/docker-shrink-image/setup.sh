#!/bin/sh
# Pull the base images through the hubmirror, so the Learner's builds and the check exclude pull time.
set -e
docker pull -q golang:1.23-alpine
docker pull -q alpine:3.20
