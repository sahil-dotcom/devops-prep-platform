#!/bin/sh
set -e
cat > .githooks/commit-msg <<'HOOK'
#!/bin/sh
# Reject commits whose subject does not start with a ticket id, e.g. "PAY-123: ".
head -n 1 "$1" | grep -qE '^[A-Z]+-[0-9]+: ' && exit 0
echo "commit-msg: start the subject with a ticket id, e.g. PAY-123: Round refunds to the cent" >&2
exit 1
HOOK
chmod +x .githooks/commit-msg
git config core.hooksPath .githooks
git add .githooks/commit-msg
git commit -q -m "OPS-7: Add commit-msg hook for ticket ids"
