#!/bin/sh
# release/2.4 cut from main, then 30 commits on main with the refund fix 17th, all pushed.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q --bare -b main /srv/origin.git
git init -q -b main /lab
cd /lab
mkdir -p features
cat > refund.py <<'PY'
def refund(order):
    total = sum(item["amount"] for item in order["items"])
    return {"order": order["id"], "refunded": total}
PY
printf '__version__ = "2.4.0-dev"\n' > version.py
git add . && c -m "Refund whole orders"
git branch release/2.4

i=1
while [ $i -le 30 ]; do
  if [ $i = 17 ]; then
    sed -i 's/for item in order\["items"\])/for item in order.get("items") or [])/' refund.py
    c -am "Fix null deref in refund handler"
  else
    printf 'def feature_%s():\n    return %s\n' $i $i > features/f$i.py
    git add features && c -m "Add feature $i"
  fi
  i=$((i + 1))
done

git switch -q release/2.4
printf '__version__ = "2.4.0"\n' > version.py && c -am "Release 2.4.0"
git switch -q main
git remote add origin /srv/origin.git
git push -q -u origin main release/2.4
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
