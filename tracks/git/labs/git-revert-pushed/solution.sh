#!/bin/sh
set -e
git revert --no-edit "$(git log --format=%H --grep='Bump upstream timeout' -1)" >/dev/null
git push -q origin main
