---
id: git-force-push-diverged
track: git
level: intermediate
title: "You rebased a shared branch and force-pushed; a teammate had pushed too. Recover."
---
You rebased the shared branch `feature/search` onto `main` and force-pushed it. Meanwhile a teammate had pushed two commits to the same branch. Now their next push is rejected and the histories have diverged. How do you recover without losing anyone's work, and how do you avoid this next time?

## Key points
- If your force push landed after theirs, their two commits are gone from the remote, but they still have them locally and in their reflog.
- The teammate fetches and replays only their own commits onto the new branch: `git rebase --onto origin/feature/search <old-base> feature/search`.
- `git pull --rebase` often does this automatically: it uses the reflog to spot that the upstream was rebased and skips the commits that were already there.
- `git merge-base --fork-point` finds the old base from the reflog.
- Prevention: `--force-with-lease` refuses if the remote moved since your last fetch, and `--force-if-includes` also catches a background fetch.
- Best: do not rebase branches others build on; merge `main` into them instead.

## Model answer
First, work out what the remote lost. If my force push came after the teammate's push, their two commits are no longer on the remote branch. Their clone still has them, on their local branch and in its reflog, and so does anyone who fetched in between. Nothing is lost yet, but nobody should force-push again until it is sorted.

The teammate's branch is now "old base plus my pre-rebase commits plus their two commits", while the remote is "new base plus my rebased commits". They need to move only their own two commits onto the new remote branch. `git fetch`, then `git rebase --onto origin/feature/search <old-tip-before-their-commits> feature/search` replays just those two. Often `git pull --rebase` does it on its own. It uses the reflog of the remote-tracking branch (`--fork-point`) to see that the upstream was rewritten, and skips the commits that were already in the old upstream. Then they push normally, and I fetch and fast-forward.

Next time I push a rewritten branch with `git push --force-with-lease --force-if-includes`. The lease refuses the push if the remote branch is not where my last fetch saw it, so I could not have overwritten the teammate's commits. `--force-if-includes` also covers an editor that fetches in the background, which would otherwise update my lease silently. The real fix is a team habit: do not rebase a branch that others push to. Merge `main` into it, and tidy the history only on personal branches.

## Follow-ups
### Why is a bare `--force-with-lease` unsafe with an editor that auto-fetches?
The lease compares against your remote-tracking ref. A background fetch has already updated that ref to include the teammate's commits, so the check passes and their work is overwritten. `--force-if-includes`, or an explicit `--force-with-lease=feature/search:<expected-sha>`, closes the gap.

### What if the teammate had not pushed their commits anywhere either?
Then their local branch and reflog are the only copy. The same `rebase --onto` works, and the lesson is to push work in progress early.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q6) ; https://www.git-tower.com/learn/git/faq/git-interview-questions
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force
- https://git-scm.com/docs/git-reflog#_description
- https://git-scm.com/docs/git-rebase#_recovering_from_upstream_rebase
- https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---rebasetruemergesfalseinteractive
- https://git-scm.com/docs/git-merge-base#_options
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes
- https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril
