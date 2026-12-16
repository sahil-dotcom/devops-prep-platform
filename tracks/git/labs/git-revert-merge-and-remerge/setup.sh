#!/bin/sh
# feature/checkout merged into main with --no-ff, two commits after it, then a fix on the branch. All pushed.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
m() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git merge -q --no-ff "$@"; }
git init -q --bare -b main /srv/origin.git
git init -q -b main /lab
cd /lab
printf 'def home():\n    return "storefront"\n' > app.py
printf '# storefront\n' > README.md
git add . && c -m "Add storefront"

git switch -q -c feature/checkout
printf 'def total(cart):\n    return sum(i["price"] * i["qty"] for i in cart["items"])\n' > cart.py && git add . && c -m "Add cart totals"
printf 'from cart import total\n\n\ndef checkout(cart):\n    return {"charge": total(cart)}\n' > checkout.py && git add . && c -m "Add checkout"
printf '\n\ndef receipt(cart):\n    return {"lines": len(cart["items"]), "charge": total(cart)}\n' >> checkout.py && c -am "Add receipts"

git switch -q main
m -m "Merge branch 'feature/checkout'" feature/checkout
printf '\nOwner: web team\n' >> README.md && c -am "Name the owning team"
printf 'def home():\n    return "storefront v2"\n' > app.py && c -am "Rename the home page"
git remote add origin /srv/origin.git
git push -q -u origin main feature/checkout

# The fix, pushed by a teammate after the merge went out.
git switch -q feature/checkout
sed -i 's/for i in cart\["items"\])/for i in cart.get("items") or [])/' cart.py
sed -i 's/len(cart\["items"\])/len(cart.get("items") or [])/' checkout.py
c -am "Handle empty carts"
git push -q origin feature/checkout
git switch -q main
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
