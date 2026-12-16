---
id: git-worktrees
track: git
level: intermediate
title: "Review a PR, keep your feature build, and fix a P1 on `release/2.4`, without stashing or recloning."
---
You are in the middle of a feature, with a long build in progress, and you are also reviewing a large pull request. Then a P1 bug needs a fix on `release/2.4`. You do not want to stash, and recloning a large repository takes twenty minutes. How do you work on all three?

## Key points
- `git worktree add -b hotfix/p1 ../api-hotfix origin/release/2.4` creates a second working directory that shares the same object store and refs.
- `git worktree add --detach ../pr-1234 <pr-sha>` gives a read-only checkout for the review.
- A branch cannot be checked out in two worktrees at once.
- `git worktree list`, `remove` and `prune` manage them; `lock` keeps one on removable media from being pruned.
- Cheaper than a second clone: no second download, and a commit made in one worktree is visible from all the others.

## Model answer
`git worktree` gives one repository several working directories, each with its own checked-out branch, index and `HEAD`, all sharing the same `.git` object store and refs. Nothing has to be downloaded again, and my feature checkout, with its build in progress, is left alone.

For the incident: `git fetch`, then `git worktree add -b hotfix/p1 ../api-hotfix origin/release/2.4`. That creates the directory `../api-hotfix` on a new branch `hotfix/p1` from the release branch. I work there, commit, push, and the PR is open within minutes. For the review: `git worktree add --detach ../pr-1234 <pr-head-sha>` gives a clean checkout of the pull request where I can run its tests without touching anything else. Commits made in any worktree are immediately visible from the others, because they share one repository.

Two rules to know. Git refuses to check out a branch that is already checked out in another worktree, which stops two directories from moving the same branch under each other. And worktrees should be cleaned up: `git worktree list` shows them, `git worktree remove ../pr-1234` deletes one, and `git worktree prune` forgets ones whose directories were deleted by hand. `git worktree lock` protects one on a disk that is not always mounted.

## Follow-ups
### What is shared between worktrees, and what is not?
Shared: objects, branches, tags and most config. Per worktree: `HEAD`, the index, and a few per-worktree refs such as `refs/bisect`. So you can bisect in one worktree while working in another.

### When is a second clone still the better choice?
When you need a different remote configuration or settings that must not be shared, or when the other checkout lives on a different machine or container.

## Sources
- Asked in: https://www.adaface.com/blog/git-interview-questions ; https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q12)
- https://git-scm.com/docs/git-worktree#_description
- https://git-scm.com/docs/git-worktree#_commands
- https://git-scm.com/docs/git-switch#_options
- https://git-scm.com/docs/git-worktree#_refs
- https://git-scm.com/docs/git-worktree#_details
