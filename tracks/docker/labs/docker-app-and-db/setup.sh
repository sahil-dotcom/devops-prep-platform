#!/bin/sh
# Pull Postgres and build the example-app image, so the Learner only has to run containers.
set -e
docker pull -q postgres:16
docker pull -q python:3.12-slim
docker build -q -t example-app -f - /lab/app <<'DOCKERFILE' >/dev/null
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
COPY wheels/ wheels/
RUN pip install --no-cache-dir --no-index --find-links wheels -r requirements.txt
COPY app.py .
CMD ["gunicorn", "app:app"]
DOCKERFILE
