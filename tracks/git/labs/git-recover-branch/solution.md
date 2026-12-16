```sh
git reflog                                  # or: git log -g --oneline
# 7cbecd5 HEAD@{2}: commit: Document PDF export   <- the old tip of feature/billing
git branch feature/billing 7cbecd5
git push -u origin feature/billing
```

- **Deleting a branch deletes a name, not commits.** The commits stay in the object store, and the reflog still points at them. Unreachable reflog entries expire after `gc.reflogExpireUnreachable` (30 days by default), and `git gc` prunes the objects after that.
- **The reflog is local.** It records where `HEAD` and each branch pointed *in this clone*. It is not pushed or cloned, so recovery has to happen on a machine that had the commits checked out or fetched.
- The entry just below `checkout: moving from feature/billing to main` is where the branch was when someone left it. Here, one extra commit on `main` means `HEAD@{1}` is `main`, not the branch.
- Without a reflog, `git fsck --lost-found` lists dangling commits. A teammate's clone, or the CI system's cache, may still have the branch too.
- Re-making the three commits by hand would give new hashes. Anything that refers to the old ones (a PR, a deploy record, a CI run) would no longer match.
