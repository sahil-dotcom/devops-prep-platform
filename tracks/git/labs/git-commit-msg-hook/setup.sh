#!/bin/sh
# A few commits with ticket prefixes and no hooks. The starting .githooks/commit-msg is untracked and not executable.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
# The files are copied in with the host's owner; Git refuses a repository owned by another user (safe.directory).
chown -R root:root /lab
cd /lab
git init -q -b main
printf 'def charge(amount):\n    return round(amount, 2)\n' > payments.py
git add payments.py && c -m "PAY-1: Add charges"
printf '\n\ndef refund(amount):\n    return -round(amount, 2)\n' >> payments.py && c -am "PAY-2: Add refunds"
chmod 644 .githooks/commit-msg
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
