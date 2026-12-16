```sh
git log --oneline -- config.yaml             # find "Bump upstream timeout to 1s"
git revert --no-edit <that commit>           # a new commit with the reverse patch
git push origin main
```

- **Revert, do not reset.** `git reset --hard` plus `git push --force` would remove commits that teammates already have. Their next pull would bring the bad commit back or fail, and anything they built on it would be stranded. A revert only adds a commit, so everyone fast-forwards.
- `git revert` undoes one commit's patch even with later commits on top, as long as they did not touch the same lines. Here the later log-level change sits elsewhere in `config.yaml`, so it applies cleanly.
- The message `Revert "..."` with `This reverts commit <sha>.` makes the undo easy to find. To bring the change back later, revert the revert.
- The check accepts an edit made by hand only if it is exactly the reverse of the bad commit. In practice `git revert` is quicker and leaves the clear message.
