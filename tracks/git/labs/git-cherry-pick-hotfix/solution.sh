#!/bin/sh
set -e
git switch -q release/2.4
git cherry-pick -x "$(git log --format=%H --grep='Fix null deref' -1 main)" >/dev/null
git push -q origin release/2.4
