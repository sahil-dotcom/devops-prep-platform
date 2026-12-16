#!/bin/sh
set -e
# The reflog entry of the last billing commit holds the old tip.
tip=$(git log -g --format='%H %gs' HEAD | grep -m1 'commit: Document PDF export' | cut -d' ' -f1)
git branch feature/billing "$tip"
git push -q -u origin feature/billing
