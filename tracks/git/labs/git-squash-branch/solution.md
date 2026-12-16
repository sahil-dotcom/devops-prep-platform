```sh
git switch feature/rate-limit
git rebase -i main
```

Edit the todo list so the limiter commits come first, then the test commits, and fold each group into one:

```
reword  wip                  -> message: Add rate limiter
fixup   add limiter
fixup   fix typo
fixup   fixup! add limiter
fixup   address review
reword  add tests            -> message: Add rate limiter tests
fixup   oops
```

- **Reordering is safe here** because the limiter and test commits touch different files. Reordering commits that touch the same lines can conflict mid-rebase. Resolve, `git add`, then `git rebase --continue`.
- `fixup` folds a commit in and drops its message, while `squash` keeps the messages for you to edit. `fixup! <subject>` commits (made with `git commit --fixup`) are placed and marked for you by `git rebase -i --autosquash`.
- **Rebasing onto `main` while squashing** gives reviewers a branch that applies on today's `main`. Merging `main` in instead would add a merge commit and noise.
- Check the result before pushing. `git diff <old tip> feature/rate-limit` should show only `main`'s two changes, and `git range-diff main <old tip> feature/rate-limit` compares the old and new series commit by commit. The old tip is in `git reflog feature/rate-limit`.
- Rewrite only branches nobody else has built on. After pushing a rewritten branch, use `git push --force-with-lease`, never plain `--force`.
- The no-editor route: `git rebase main`, `git reset --soft main`, then `git commit` twice, staging `src/` and `tests/` separately.
