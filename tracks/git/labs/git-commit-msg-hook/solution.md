```sh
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
git commit -m "OPS-7: Add commit-msg hook for ticket ids"
```

- **`.git/hooks` is not shared.** It is not tracked, and a clone starts with only Git's sample hooks. A tracked folder plus `core.hooksPath` is the plain-Git way to share hooks. Each developer still runs the `git config` once, often from a `make setup` or bootstrap script. Frameworks such as pre-commit do the same job with more structure.
- **Git skips a hook that is not executable** (it warns, with `advice.ignoredHook`). The mode is part of the commit (`100755` against `100644`), so `chmod +x` before `git add`, or use `git update-index --chmod=+x`.
- **`commit-msg` gets the message file as `$1`.** Exiting non-zero aborts the commit. Write the reason to stderr, so the developer sees how to fix it.
- **Client-side hooks are advice, not enforcement.** `git commit --no-verify` skips `commit-msg` and `pre-commit`, and nothing forces anyone to set `core.hooksPath`. To actually enforce the rule, check on the server: a `pre-receive` hook, a hosting service's push rules, or a CI check on every pull request. Keep the client hook for fast feedback.
