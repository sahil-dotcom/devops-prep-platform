#!/bin/sh
# The fixed compose.yaml is laid over /lab; recreating the container is the step that is not a file edit.
docker compose up -d 2>&1
