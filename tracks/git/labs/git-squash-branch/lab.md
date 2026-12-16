# Turn a messy branch into a reviewable series

`/lab` is the `gateway` service. `feature/rate-limit` is ready for review, but its history is not:

```
wip
add limiter
fix typo
add tests
fixup! add limiter
oops
address review
```

`main` has also moved on by two commits since the branch was started. Before you open the pull request, rewrite `feature/rate-limit` so that:

- it sits on top of the current `main` (no merge commits)
- it has exactly **two** commits, in this order: `Add rate limiter` (only `src/` changes) and `Add rate limiter tests` (only `tests/` changes)
- the final code is exactly what the branch has now, plus `main`'s two new commits
- `main` itself is not changed

The branch has not been pushed, so rewriting it is safe.

Useful commands: `git log --oneline --graph --all`, `git rebase -i`, `git rebase --abort`, `git diff`, `git range-diff`.
