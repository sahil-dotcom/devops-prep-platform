---
id: git-detached-head
track: git
level: beginner
title: "You checked out tag `v2.3.0`, made two commits, and Git says HEAD is detached."
---
To debug a production issue you ran `git checkout v2.3.0`, found the bug, and made two commits with a fix. Now Git says "HEAD detached at v2.3.0". What does that mean, and how do you keep those two commits?

## Key points
- Detached HEAD means `HEAD` points straight at a commit, not at a branch; new commits are reachable only from `HEAD`.
- Before switching away, `git switch -c fix/v2.3-crash` (or `git branch <name>`) gives the commits a branch.
- If you already switched away, the commits are still in `git reflog` and can be branched from there.
- Commits no branch or tag reaches become eligible for pruning once their reflog entries expire.
- Detaching on purpose is normal for read-only work: inspecting a tag, CI builds, bisect.

## Model answer
Normally `HEAD` points at a branch, and the branch points at a commit. A new commit moves the branch forward. Checking out a tag (or any commit hash) puts `HEAD` directly on the commit, with no branch in between. I can still commit, and `HEAD` moves forward, but no branch name follows. As soon as I switch to another branch, nothing refers to those two commits any more.

So before leaving, I give them a name: `git switch -c fix/v2.3-crash`. That creates a branch at the current commit and attaches `HEAD` to it. Then I can push it, open a pull request, or cherry-pick the fix onto `main` and the release branches.

If I had already switched away, the commits are not gone yet. `git reflog` lists where `HEAD` has been, including both commits. `git branch fix/v2.3-crash <sha>` brings them back. Git also prints the hash when you leave a detached HEAD with commits on it. Commits that nothing refers to are pruned by garbage collection after their reflog entries expire, so this should be done soon, not next month.

## Follow-ups
### Why would you use `git switch --detach` on purpose?
For throwaway inspection, such as checking an old release, a CI build of a tag, or bisecting, where no branch should move. It makes the intent explicit.

### You want to keep the fix for the 2.3 line. Where does it go?
On a maintenance branch created from the tag, `git switch -c release/2.3 v2.3.0`, so later patch releases can be tagged from it.

## Sources
- Asked in: https://www.git-tower.com/learn/git/faq/git-interview-questions ; https://kodekloud.com/blog/git-interview-questions/ (Q21)
- https://git-scm.com/docs/git-checkout#_detached_head
- https://git-scm.com/docs/git-switch#_options
- https://git-scm.com/docs/git-reflog#_description
- https://git-scm.com/docs/git-gc#_description
- https://git-scm.com/docs/git-reflog#_options_for_expire
