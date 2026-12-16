#!/bin/sh
# 40 commits on main: the key added at commit 12 and replaced at 28. release/1.0 and the annotated tag v1.0 at commit 30. All pushed.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q --bare -b main /srv/origin.git
git init -q -b main /lab
cd /lab
mkdir -p config ledger
printf 'aws:\n  region: eu-west-1\n  access_key_id: AKIAIOSFODNN7EXAMPLE\n\ndatabase:\n  pool: 5\n' > config/settings.yaml
printf 'entries = []\n' > ledger/book.py
git add . && c -m "Add ledger service"
i=2
while [ $i -le 40 ]; do
  case $i in
    12) sed -i 's|^  access_key_id: AKIAIOSFODNN7EXAMPLE$|&\n  secret_access_key: wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY|' config/settings.yaml; msg="Configure S3 export credentials" ;;
    28) sed -i 's|secret_access_key: .*|secret_access_key: ${AWS_SECRET}|' config/settings.yaml; msg="Read the S3 secret from the environment" ;;
    *) printf 'def entry_%s(amount):\n    entries.append(%s * amount)\n' $i $i >> ledger/book.py; msg="Add ledger rule $i" ;;
  esac
  c -am "$msg"
  if [ $i = 30 ]; then git branch release/1.0; git tag -a v1.0 -m "ledger 1.0"; fi
  i=$((i + 1))
done
git remote add origin /srv/origin.git
git push -q -u origin main release/1.0 v1.0
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
