#!/bin/sh
set -e
export FILTER_BRANCH_SQUELCH_WARNING=1
git filter-branch -f --tree-filter "sed -i 's#wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY#REDACTED#' config/settings.yaml" --tag-name-filter cat -- --all >/dev/null 2>&1
git for-each-ref --format='%(refname)' refs/original | xargs -r -n 1 git update-ref -d
git reflog expire --expire=now --all
git gc -q --prune=now
git push -q --force origin 'refs/heads/*:refs/heads/*' 'refs/tags/*:refs/tags/*'
git -C /srv/origin.git gc -q --prune=now
git fetch -q origin
