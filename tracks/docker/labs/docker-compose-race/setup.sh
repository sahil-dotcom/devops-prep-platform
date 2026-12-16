#!/bin/sh
# Build the app and start the stack once, so the Learner arrives at an app that crashed and restarted on its way up.
set -e
docker pull -q postgres:16
docker pull -q python:3.12-slim
docker compose build -q
docker compose up -d --quiet-pull 2>&1
