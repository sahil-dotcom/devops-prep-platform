---
id: git-leaked-secret
track: git
level: senior
title: "An AWS key was committed 40 commits ago and pushed. What do you do, in order?"
fromLab: git-purge-secret
---
An AWS access key was committed to `main` 40 commits ago and pushed. The repository is internal, but it is mirrored to two other systems. Walk me through what you do, in order.

## Key points
- First revoke and rotate the key: anyone who cloned has it, and once it is dead the history is a cleanup task, not an emergency.
- A new commit that deletes the line does not help: every older commit still has it; find all occurrences with `git log -S'<key>' --all`.
- Rewrite in a fresh clone with `git filter-repo --replace-text` (or `--path <file> --invert-paths`); `git filter-branch`'s own manual recommends filter-repo instead.
- Every commit from the first affected one onwards gets a new hash, so tags, open PRs and everyone's branches are affected.
- Coordinate: freeze pushes, force-push every ref to every mirror, have the hosting service purge cached views and PR refs, and make everyone re-clone.
- Prevent repeats: secret scanning in a server-side `pre-receive` hook or CI, plus a client `pre-commit` hook for fast feedback.

## Model answer
Step one is not Git at all. I revoke the key in IAM and issue a new one, and I check CloudTrail for any use of the old key since it was pushed. Everyone who cloned, every CI cache and both mirrors have the key, and no history rewrite reaches those copies. Rotation is what actually makes the leak harmless.

Then I decide whether to rewrite at all. A dead key in history is low risk. Rewriting a widely used repository is disruptive, but secret-scanning tools and auditors will keep flagging it, so usually we do it. Deleting the line in a new commit does nothing for history: all 40 older commits, and any tag on them, still contain it. `git log -S'<key>' --all --oneline` shows where it appears. In a fresh mirror clone I run `git filter-repo --replace-text expressions.txt` with the key mapped to `REDACTED`, or `--path config/creds.yaml --invert-paths` to drop the file entirely. `filter-branch` can do it too, but its own documentation warns against it and recommends filter-repo. Afterwards `git log -S` finds nothing on any ref.

Every commit from the leak onwards now has a new hash. So I freeze pushes, then force-push all branches and tags to the primary and to both mirrors (`git push --force --mirror` where appropriate). The hosting service may still serve the old commits through PR refs and caches, so I ask its support to purge them and run gc. Everyone re-clones, because an old clone that pushes or merges brings the key straight back. Open PRs must be rebased onto the new history. Finally, prevention: secret scanning in a `pre-receive` hook or required CI check, which cannot be skipped, plus a `pre-commit` hook so developers get the feedback before they push.

## Follow-ups
### When would you not rewrite history at all?
When the key is rotated, the repository is widely cloned and forked, and a coordinated rewrite would cost more than a dead credential in history. The filter-repo manual itself notes that rotation may be enough.

### Why a fresh clone for the rewrite?
filter-repo refuses to run on a repository that is not a fresh clone, unless forced. Rewriting a working clone risks mixing in local-only branches and stashes, and losing work if something goes wrong.

## Sources
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q26) ; https://www.adaface.com/blog/git-interview-questions ; https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q2)
- https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt
- https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring
- https://git-scm.com/docs/git-filter-branch#_warning
- https://git-scm.com/docs/githooks#pre-receive
- https://git-scm.com/docs/githooks#_pre_commit
