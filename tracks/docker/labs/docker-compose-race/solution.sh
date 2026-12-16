#!/bin/sh
# The fixed compose.yaml is laid over /lab; recreating the stack is the step that is not a file edit.
docker compose up -d 2>&1
