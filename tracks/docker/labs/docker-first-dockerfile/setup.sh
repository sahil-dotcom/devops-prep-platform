#!/bin/sh
# Pull the base image through the hubmirror, so the Learner's builds and the check exclude pull time.
set -e
docker pull -q python:3.12-slim
