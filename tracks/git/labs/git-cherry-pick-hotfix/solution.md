```sh
git log --oneline --grep='Fix null deref' main    # find the fix
git switch release/2.4
git cherry-pick -x <fix>
git push origin release/2.4
```

- **Cherry-pick copies a change, not a commit.** The new commit has the same patch, but a different parent and so a different hash. `git patch-id` (what the check uses) and `git cherry -v release/2.4 main` can tell that the two are the same change.
- **`-x`** appends `(cherry picked from commit <sha>)`. Anyone looking at the release branch, or at an incident review, can trace the backport to the original. Use it when the original is on a public branch. It adds nothing useful for a private one.
- Merging `main` into `release/2.4` would bring all 30 commits, untested features included. That is why release branches take fixes one cherry-pick at a time.
- Fix on `main` first, then backport. The fix then cannot be lost the next time a release is cut from `main`.
- If the pick conflicts (the code drifted between branches), resolve it, `git add`, `git cherry-pick --continue`, and say so in the message.
