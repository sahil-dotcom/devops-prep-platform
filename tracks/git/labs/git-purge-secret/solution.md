```sh
export FILTER_BRANCH_SQUELCH_WARNING=1
git filter-branch --tree-filter \
  "sed -i 's#wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY#REDACTED#' config/settings.yaml" \
  --tag-name-filter cat -- --all

# The old history is still in .git: drop the backups and the reflog, then the objects
git for-each-ref --format='%(refname)' refs/original | xargs -n 1 git update-ref -d
git reflog expire --expire=now --all
git gc --prune=now

git push --force origin 'refs/heads/*:refs/heads/*' 'refs/tags/*:refs/tags/*'
git -C /srv/origin.git gc --prune=now        # origin is a repository you can reach here
```

With `git filter-repo`, the same rewrite is `git filter-repo --replace-text <file>` with a line `wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY==>REDACTED`. It rewrites all refs, tags included, and removes the old objects from the clone itself. It also removes the `origin` remote on purpose, so you add it back before force-pushing.

- **Rotate first, then rewrite.** Once a key is pushed, assume it was copied: clones, forks, CI caches and backups all hold it. Rewriting history stops *new* exposure. Only rotation makes the leaked key useless. Here, rotation was already done.
- **A commit that deletes the line is not enough.** Every older commit, and every tag on one, still has the key. That is why the whole history must change, and why every commit hash from the leak onwards changes too.
- **Rewrite every ref.** `-- --all` covers all branches and remote-tracking refs, and `--tag-name-filter cat` rewrites tags to point at the new commits. Rewrite only `main`, and `release/1.0` and `v1.0` still carry the key.
- **Old objects survive the rewrite.** filter-branch keeps `refs/original/*` as a backup, the reflog points at the old commits, and the objects stay until `gc` prunes them. The server keeps them too after a force push. Here you can `gc` origin yourself. On GitHub or GitLab, cached views, pull request refs and forks keep them until the host's support purges them.
- **Tell everyone to re-clone.** An old clone that pushes or merges brings the key straight back. A secret scanner in a pre-receive hook or CI stops the next leak.
