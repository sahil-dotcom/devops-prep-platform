---
id: git-deleted-branch-recovery
track: git
level: intermediate
title: "A teammate deleted `feature/billing` locally and on the remote. Bring it back."
fromLab: git-recover-branch
---
A teammate cleaned up branches with `git branch -D feature/billing` and `git push origin --delete feature/billing`. The branch had three commits that were never merged. How do you bring it back, with the original commits?

## Key points
- Deleting a branch deletes the ref (and its own reflog), not the commits.
- Find the old tip in the `HEAD` reflog of a clone that had it checked out, e.g. the entry before `checkout: moving from feature/billing to main`.
- Anyone who fetched before the delete and has not pruned still has `origin/feature/billing` pointing at it.
- Without a reflog, `git fsck --lost-found` lists dangling commits to inspect with `git show`.
- Recreate with `git branch feature/billing <sha>` and `git push -u origin feature/billing`.
- `git branch -d` would have refused unmerged work; `-D` forced it.

## Model answer
A branch is a pointer, and deleting it removes the pointer (and that branch's own reflog), not the commits it pointed to. The job is to find the hash of the old tip, and there are several places to look.

On the teammate's machine, the `HEAD` reflog still records every checkout and commit made on the branch. `git reflog`, then look for the last commit on `feature/billing`, or for the line `checkout: moving from feature/billing to main`: the entry just below it is where the branch was. On anyone else's clone that fetched before the delete and has not run `git fetch --prune`, `origin/feature/billing` still points at the tip. If no reflog helps, `git fsck --lost-found` lists dangling commits, and `git show` on each finds the right one.

With the hash, `git branch feature/billing <sha>` recreates the branch, and `git push -u origin feature/billing` restores it on the remote and sets the upstream. I check the hash against what CI or the PR page shows for the old branch. Recreating the commits by hand would give new hashes, and links from PRs and CI runs would no longer match. Note also that `-d` refuses to delete a branch with unmerged commits. Using `-D` is what made this possible, and that is worth saying in the follow-up with the team.

## Follow-ups
### How do you stop this happening on the server?
Branch protection on the hosting service. On a self-hosted server, an `update` or `pre-receive` hook can reject deletes of protected refs: a delete arrives as an update whose new value is all zeros.

### How long do you have?
Until garbage collection prunes the unreachable commits. In a clone, that is after their reflog entries expire, 30 days by default for unreachable entries. The server keeps them until its own gc.

## Sources
- Asked in: https://www.git-tower.com/learn/git/faq/git-interview-questions ; https://hackr.io/blog/git-interview-questions (Q34)
- https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--d
- https://git-scm.com/docs/git-reflog#_description
- https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---prune
- https://git-scm.com/docs/git-fsck#_options
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---set-upstream
- https://git-scm.com/docs/githooks#pre-receive
