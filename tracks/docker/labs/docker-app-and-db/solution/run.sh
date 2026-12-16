#!/bin/sh
set -e
docker network create appnet
docker volume create pgdata
docker run -d --name db --network appnet -v pgdata:/var/lib/postgresql/data -e POSTGRES_PASSWORD=pw postgres:16
docker run -d --name app --network appnet -p 8000:8000 -e PORT=8000 \
  -e DATABASE_URL=postgresql://postgres:pw@db/postgres example-app
