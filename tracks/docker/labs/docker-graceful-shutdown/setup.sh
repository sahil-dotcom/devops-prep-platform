#!/bin/sh
# Build the image and start it as the container app, so the Learner can time docker stop on it straight away.
set -e
docker pull -q python:3.12-slim
docker build -q -t app . >/dev/null
docker run -d --name app -p 8000:8000 -e DATABASE_URL=postgresql://unused/db app >/dev/null
