#!/bin/sh
# Stands in for pip install from the company's private package index, which needs a token.
# There is no real index: this checks that a token was given, then installs the tiny module private_pkg.
set -e
if [ -z "$INDEX_TOKEN" ]; then
  echo "install-private.sh: INDEX_TOKEN is not set, so the private index refuses the download" >&2
  exit 1
fi
site=$(python -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])')
echo 'VERSION = "1.0"' > "$site/private_pkg.py"
echo "installed private_pkg 1.0"
