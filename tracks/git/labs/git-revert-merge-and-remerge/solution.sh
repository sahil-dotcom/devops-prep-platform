#!/bin/sh
set -e
git switch -q main
merge=$(git log --merges --format=%H -1 main)
git revert --no-edit -m 1 "$merge" >/dev/null
git push -q origin main
git revert --no-edit HEAD >/dev/null
git merge -q --no-edit feature/checkout
git push -q origin main
