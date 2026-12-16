---
id: git-wrong-branch-commits
track: git
level: beginner
title: "You made three commits on `main` that belonged on a feature branch. Fix it."
---
You have just made three commits on your local `main`, and realise they should have been on a new branch, `feature/export`. Nothing is pushed yet. How do you move them?

## Key points
- A branch is only a movable pointer to a commit, so moving commits means creating a branch at the current tip and moving `main` back.
- `git branch feature/export` at the current tip keeps the three commits on the new branch.
- `git reset --hard origin/main` (or `HEAD~3`) then moves `main` back; safe because nothing was pushed.
- Check `git status` first: `reset --hard` throws away uncommitted changes.
- To put the commits onto an existing branch instead, `git cherry-pick` them there, then reset `main`.

## Model answer
A branch in Git is just a name that points at a commit, so nothing has to be copied. The three commits already exist. I only need a new name pointing at them, and `main` pointing back where it was.

First I check `git status` for uncommitted work, because the next step discards it. Then `git branch feature/export` creates the branch at the current tip, so the three commits now belong to it as well. Then, still on `main`, `git reset --hard origin/main` moves `main` back to what the remote has (`HEAD~3` works too, if I am sure of the count). Finally `git switch feature/export` and carry on there. `git log --oneline --graph --all` confirms the picture: `main` at the remote's commit, and the feature branch three commits ahead.

If the commits belonged on a branch that already exists, I would switch to it, `git cherry-pick` the three commits (oldest first, or as a range `A^..C`), and then reset `main` the same way. This is only safe because the commits were never pushed. Rewriting `main` after others have fetched it is a different problem.

## Follow-ups
### What if you had already pushed `main`?
Then do not reset a shared branch. Revert the three commits on `main` (or get the team's agreement for a `--force-with-lease` push), and cherry-pick them onto the feature branch.

### Why is the reset safe even though it looks destructive?
The commits are still reachable from `feature/export`, and `main`'s old position is in the reflog (`git reflog main`), so nothing is lost.

## Sources
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q25)
- https://git-scm.com/book/en/v2/Git-Branching-Branches-in-a-Nutshell
- https://git-scm.com/docs/git-branch#_description
- https://git-scm.com/docs/git-reset#_options
- https://git-scm.com/docs/git-cherry-pick#_description
- https://git-scm.com/docs/git-revert#_description
