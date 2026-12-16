#!/bin/sh
set -e
git switch -q feature/rate-limit
git rebase -q main
git reset -q --soft main
git restore --staged tests
git commit -q -m "Add rate limiter"
git add tests
git commit -q -m "Add rate limiter tests"
git switch -q main
