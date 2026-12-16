---
id: git-reset-hard-recovery
track: git
level: intermediate
title: "You ran `git reset --hard HEAD~5` and lost a day of commits. Recover them."
---
On your feature branch you meant to drop one commit and ran `git reset --hard HEAD~5` instead. Five commits, a day of work, are gone from `git log`. You had also staged a new file that was never committed. What can you get back, and how?

## Key points
- The commits still exist: `git reflog` (or `git reflog show <branch>`) lists where the branch and `HEAD` pointed before the reset.
- `git reset --hard HEAD@{1}` (or `ORIG_HEAD`, which reset saves) moves the branch back; `git branch rescue <sha>` is the cautious version.
- Staged content was already written as a blob: `git fsck --lost-found` writes dangling blobs to `.git/lost-found/other/`.
- Edits that were never staged or committed are gone; Git never stored them.
- Act soon: unreachable reflog entries expire after 30 days by default, then `gc` can prune the objects.
- The reflog is local to this clone; another machine or a fresh clone does not have it.

## Model answer
`reset --hard` moved the branch pointer back five commits and overwrote the working tree. It did not delete the commits. Every move of `HEAD` and of each branch is recorded in the reflog, so `git reflog` shows the reset as the newest entry and the commit I was on just before it. That is usually `HEAD@{1}`, and Git also saves the previous position in `ORIG_HEAD`.

So `git reset --hard HEAD@{1}`, or `ORIG_HEAD`, puts the branch back on the original tip. If I am unsure which entry is right, I first `git branch rescue <sha>` and inspect it with `git log rescue`. That way a wrong guess loses nothing. Then I check that `git rev-parse <branch>` is the hash the reflog showed before the reset, so I know I have the original commits back and not lookalikes.

The staged file is a separate case. `git add` writes the content into the object store immediately, so the blob exists even though no commit points at it. `git fsck --lost-found` writes dangling blobs into `.git/lost-found/other/`, where I can find the file by its content. Changes I never staged were never stored by Git, and those are gone. None of this survives forever: reflog entries for unreachable commits expire after 30 days by default, and then `git gc` can prune the objects. The reflog also exists only in this clone.

## Follow-ups
### How would you undo the reset if you had only wanted to drop the last commit?
After recovering, `git reset --hard HEAD~1` drops it. If the commit was in the middle, use `git rebase -i` and `drop` it, or `git revert` it if the branch is shared.

### Why does `git reset --soft` not have this problem with the working tree?
`--soft` moves only the branch pointer. `--mixed` also resets the index, and only `--hard` overwrites the working tree.

## Sources
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q27) ; https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q13)
- https://git-scm.com/docs/git-reflog#_description
- https://git-scm.com/docs/gitrevisions#_specifying_revisions
- https://git-scm.com/docs/git-reset#_examples
- https://git-scm.com/docs/git-fsck#_options
- https://git-scm.com/docs/git-reflog#_options_for_expire
- https://git-scm.com/book/en/v2/Git-Tools-Revision-Selection#_git_reflog
