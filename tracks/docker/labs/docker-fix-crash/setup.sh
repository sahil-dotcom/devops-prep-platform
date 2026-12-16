#!/bin/sh
# Postgres on appnet, then the broken app via run.sh, so the Learner arrives at a crashed container.
set -e
docker pull -q postgres:16
docker pull -q python:3.12-slim
docker network create appnet >/dev/null
docker run -d --name db --network appnet -v pgdata:/var/lib/postgresql/data -e POSTGRES_PASSWORD=pw postgres:16 >/dev/null
sh /lab/run.sh >/dev/null
