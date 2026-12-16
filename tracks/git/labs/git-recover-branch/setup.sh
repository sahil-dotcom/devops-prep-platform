#!/bin/sh
# feature/billing with three unmerged commits, pushed, then deleted locally and on origin, then one more commit on main.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q --bare -b main /srv/origin.git
git init -q -b main /lab
cd /lab
mkdir -p invoicing
printf 'def total(lines):\n    return sum(l["amount"] for l in lines)\n' > invoicing/core.py
printf '# invoicing\n' > README.md
git add . && c -m "Add invoice totals"
printf 'def tax(amount, rate):\n    return round(amount * rate, 2)\n' >> invoicing/core.py && c -am "Add tax helper"
git remote add origin /srv/origin.git
git push -q -u origin main

git switch -q -c feature/billing
printf 'def render_pdf(invoice):\n    raise NotImplementedError\n' > invoicing/pdf.py && git add . && c -m "Sketch invoice PDF rendering"
printf 'def render_pdf(invoice):\n    return b"%%PDF-1.7 " + str(invoice["id"]).encode()\n' > invoicing/pdf.py && c -am "Render invoice id into the PDF"
printf '\nPDF export: invoicing.pdf.render_pdf\n' >> README.md && c -am "Document PDF export"
git push -q -u origin feature/billing

git switch -q main
git branch -q -D feature/billing
git push -q origin --delete feature/billing
git fetch -q --prune
printf 'Owner: billing team\n' >> README.md && c -am "Name the owning team"
git push -q origin main
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
