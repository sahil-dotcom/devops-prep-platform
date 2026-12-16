#!/bin/sh
# Pull the base image, then add what a real checkout carries: a .git folder and bytecode caches.
set -e
docker pull -q python:3.12-slim
git config --global --add safe.directory /lab # /lab belongs to the host user
git -C /lab init -q
git -C /lab add -A
git -C /lab -c user.name=lab -c user.email=lab@example.invalid commit -qm 'Example App'
mkdir -p /lab/app/__pycache__
echo 'stale bytecode' > /lab/app/__pycache__/app.cpython-312.pyc
