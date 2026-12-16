#!/bin/sh
# Rebuild the image and restart the app container. Run it with: sh run.sh
set -e
docker rm -f app >/dev/null 2>&1 || true
docker build -q -t app .
docker run -d --name app --network appnet -p 8000:8000 \
  -e DATABASE_URL=postgresql://postgres:pw@db/postgres app
