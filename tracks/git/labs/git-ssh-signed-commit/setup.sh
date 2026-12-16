#!/bin/sh
# An unsigned release/2.4 tip, a fresh ed25519 release key, and an empty allowed_signers.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q -b main /lab
cd /lab
printf 'def invoice(total):\n    return {"total": total}\n' > billing.py
git add billing.py && c -m "Add billing"
git switch -q -c release/2.4
printf '__version__ = "2.4.0"\n' > version.py && git add version.py && c -m "Release 2.4.0"
printf '__version__ = "2.4.1"\n' > version.py && c -am "Release 2.4.1"
git switch -q main
mkdir -p /root/.ssh && chmod 700 /root/.ssh
rm -f /root/.ssh/release_ed25519 /root/.ssh/release_ed25519.pub
ssh-keygen -q -t ed25519 -N '' -C release@example.com -f /root/.ssh/release_ed25519
: > allowed_signers
echo allowed_signers >> .git/info/exclude
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
