#!/bin/sh
# Build and start the stack, so the Learner arrives while the workers are being killed.
set -e
docker pull -q python:3.12-slim
docker compose build -q
docker compose up -d 2>&1
