#!/bin/sh
set -e
test -f /lab/app/app.py && test -d /lab/app/wheels # the Example App is in place before setup runs
docker pull -q python:3.12-slim
docker pull -q postgres:16
