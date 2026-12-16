#!/bin/sh
# A Git repo, so actionlint in the terminal finds the project root. Safe to rerun: git init on a repo only reinitialises it.
set -e
git init -q /lab
