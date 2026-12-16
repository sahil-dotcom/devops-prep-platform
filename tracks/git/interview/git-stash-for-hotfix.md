---
id: git-stash-for-hotfix
track: git
level: beginner
title: "You are halfway through a change when an incident needs a fix on `release/2.4`."
---
You are halfway through a change on your feature branch, with edited files and two new files that are not tracked yet. An incident needs a one-line fix on `release/2.4` right now, and your work is not ready to commit. What do you do?

## Key points
- `git stash push -u -m "wip export"` saves tracked changes and, with `-u`, untracked files, leaving a clean tree.
- Switch, fix, commit, push, then `git switch -` back and `git stash pop` (applies and drops) or `apply` (keeps the entry).
- If `pop` conflicts, the stash entry is kept, so nothing is lost.
- Without `-u`, untracked files stay in the working tree and follow you to the other branch.
- Alternative that does not touch your tree at all: `git worktree add ../hotfix release/2.4`.

## Model answer
`git stash push -u -m "wip export"` takes my uncommitted changes, both staged and unstaged, and with `-u` the untracked files too. It saves them as a stash entry and leaves a clean working tree. `-u` matters here: plain `git stash` leaves untracked files where they are, so they would follow me onto `release/2.4` and could end up in the hotfix.

Then `git switch release/2.4`, `git pull --ff-only`, make the fix, run the tests, commit and push. Back on my branch with `git switch -`, `git stash pop` reapplies the changes and drops the entry. If it conflicts, Git keeps the entry, so nothing is lost: I resolve and then `git stash drop`. `git stash list` and `git stash show -p stash@{0}` show what is stashed.

For anything longer than a few minutes, or when the build of the feature branch is slow to redo, I prefer `git worktree add ../hotfix release/2.4`. That gives a second working directory on the release branch, sharing the same repository, and my half-done work is not touched at all.

## Follow-ups
### You ran `git stash drop` by mistake. Is the work gone?
Not straight away. A stash is a commit, and `git fsck --unreachable` (or `--lost-found`) lists dangling commits. Find yours, then `git stash apply <sha>`. It stays recoverable until garbage collection prunes it.

### Why not just commit a "wip" commit instead?
That works too, and some people prefer it. `git reset HEAD~1` afterwards undoes it. A stash keeps the branch history clean without that extra step.

## Sources
- Adapted from: https://kodekloud.com/blog/git-interview-questions/ (Q14) ; https://www.git-tower.com/learn/git/faq/git-interview-questions
- https://git-scm.com/docs/git-stash#_options
- https://git-scm.com/docs/git-stash#_commands
- https://git-scm.com/docs/git-stash#_examples
- https://git-scm.com/docs/git-worktree#_description
