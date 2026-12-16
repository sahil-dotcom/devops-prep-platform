---
id: git-diverged-branch
track: git
level: beginner
title: "`git push` is rejected: your branch and `origin/main` have diverged. Synchronise."
---
`git push` is rejected, and `git status` says: "Your branch and 'origin/main' have diverged, and have 2 and 3 different commits each, respectively." What does that mean, and how do you get your two commits pushed?

## Key points
- Both sides added commits since the common ancestor: neither contains the other, so the push would not be a fast-forward and the remote refuses it.
- `git fetch` first, then look: `git log --oneline --graph HEAD...origin/main`.
- Integrate with `git pull --rebase` (replays your two unpushed commits on top, linear) or a merge (`git pull --no-rebase`).
- Plain `git pull` refuses diverged branches until you choose, with `pull.rebase` or `pull.ff`.
- Never fix it with `git push --force` on a shared branch: that deletes the teammates' three commits.

## Model answer
Your local `main` and the remote's `main` share an ancestor, and since then you have made 2 commits and others have pushed 3. Neither branch contains the other. A push can only move the remote branch forward, to a commit that already contains what it points at, so the remote rejects it as a non-fast-forward.

I start with `git fetch`, so `origin/main` is current, and look at the shape: `git log --oneline --graph HEAD...origin/main`, or `git rev-list --left-right --count HEAD...origin/main`, which prints the 2 and 3. Then I integrate. `git pull --rebase` (or `git rebase origin/main`) replays my two commits on top of the three new ones, giving a linear history. That only rewrites commits nobody else has. `git pull --no-rebase` makes a merge commit instead. Either way I resolve any conflicts, run the tests, and push normally.

Plain `git pull` in current Git stops on diverged branches and asks you to pick merge or rebase, through `pull.rebase` or `pull.ff`. That is deliberate. What I would not do is `git push --force`. It makes the remote match my branch, which means deleting the three commits other people pushed.

## Follow-ups
### Which do you set as the team default, and why?
Often `pull.rebase=true` for topic branches, to avoid meaningless merge commits like "Merge origin/main into main". Shared integration branches are updated only by fast-forward or by reviewed merges.

### Rebasing replays your commits. When is that a problem?
When those commits are already pushed and others have built on them. Rebasing rewrites them with new hashes, and those people end up with diverged histories in turn.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q15) ; adapted from https://kodekloud.com/blog/git-interview-questions/ (Q7)
- https://git-scm.com/docs/git-push#_note_about_fast_forwards
- https://git-scm.com/docs/git-fetch#_description
- https://git-scm.com/docs/git-rev-list#_description
- https://git-scm.com/docs/git-pull#_description
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-pullrebase
