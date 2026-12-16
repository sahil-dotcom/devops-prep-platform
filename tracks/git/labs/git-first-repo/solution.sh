#!/bin/sh
set -e
git init -q -b main
git config user.name "Dana Ops"
git config user.email dana@example.com
printf '*.log\nbuild/\n' > .gitignore
git add .gitignore
git commit -q -m "Ignore logs and build output"
git add .
git commit -q -m "Add payments API"
