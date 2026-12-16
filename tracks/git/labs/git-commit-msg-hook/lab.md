# Enforce ticket prefixes with a shared hook

`/lab` is the `payments` repository. The team wants every commit subject to start with a ticket id, so release notes and incident reviews can link commits to tickets:

```
PAY-123: Round refunds to the cent
```

Write a `commit-msg` hook that enforces this, and share it through the repository, so that:

- the hook lives in the tracked folder `.githooks/` as `.githooks/commit-msg` (a starting file is open in the editor), and it is committed **executable**
- this repository runs hooks from `.githooks` (`core.hooksPath`)
- in a fresh clone set up the same way, a commit with the subject `fix stuff` or `PAY-42 fix stuff` (no colon) is **rejected**, and `PAY-42: fix stuff` is **accepted**
- the commit that adds the hook passes the rule itself

The ticket id is upper-case letters, a hyphen, digits, then `: `.

Useful commands: `chmod +x`, `git config core.hooksPath`, `git add`, `git commit`, `git ls-files -s`, `git commit --allow-empty -m "..."` to try the hook.
