#!/bin/sh
# v1.0 then 64 commits that each retune tax.sh; commit 37 makes the rate 21%; commits 20, 45 and 50 do not build.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q -b main /lab
cd /lab
cat > test.sh <<'SH'
#!/bin/sh
# Exit 0: pass. Exit 1: wrong total. Exit 125: this commit does not build, so it cannot be tested.
out=$(sh ./tax.sh 100 2>/dev/null)
[ $? = 3 ] && { echo "SKIP: tax.sh does not build"; exit 125; }
[ "$out" = 120 ] && { echo "PASS: 100 + VAT = 120"; exit 0; }
echo "FAIL: 100 + VAT should be 120, got $out"
exit 1
SH
chmod +x test.sh
tax() { # $1 commit number; the rate is base + adj, 20 until commit 37 and 21 from it.
  adj=$((10 - $1 % 7)); [ $1 -ge 37 ] && adj=$((adj + 1))
  { echo '#!/bin/sh'; echo "# Adds VAT to an amount. Tuning revision $1."
    case $1 in 20|45|50) echo 'echo "tax.sh: missing rates table" >&2; exit 3' ;; esac
    echo "base=$((10 + $1 % 7))"; echo "adj=$adj"; echo 'echo $(( $1 + $1 * (base + adj) / 100 ))'; } > tax.sh
}
tax 0 && git add . && c -m "Add VAT calculation and its test"
git tag -a v1.0 -m "pricing 1.0"
i=1
while [ $i -le 64 ]; do tax $i; c -am "Retune the VAT split (revision $i)"; i=$((i + 1)); done
: > answer.txt
echo answer.txt >> .git/info/exclude
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
