---
id: git-revert-pushed-commit
track: git
level: beginner
title: "A commit you pushed to `main` an hour ago broke the build. Undo it."
fromLab: git-revert-pushed
---
An hour ago you pushed a commit to the shared `main`, and it broke the build. Several teammates have already pulled. How do you undo it, and why that way?

## Key points
- `git revert <sha>` makes a new commit that undoes the change, without rewriting history, so it is safe on a shared branch.
- `git reset` plus a force push rewrites history others have pulled; their next push can bring the commit back, or they must recover by hand.
- Several commits: revert each, or `git revert --no-commit A^..B` and commit once.
- If the bad commit is a merge, `git revert -m 1 <merge>`.
- The revert pushes normally, because it is a fast-forward for the remote.

## Model answer
On a shared branch I undo by adding history, not removing it. `git revert <sha>` creates a new commit whose patch is the exact reverse of the bad one. Commits made after it stay, as long as they did not touch the same lines. Then `git push origin main` goes through like any other push, because the remote only moves forward.

The alternative, `git reset --hard <sha>~1` plus `git push --force`, removes the commit from `main` but not from everyone's clone. Teammates who pulled now have a `main` that disagrees with the remote. A normal `git pull` merges the bad commit straight back, and anything they built on top is orphaned. A force push can also wipe commits someone else pushed in the meantime.

If several commits are bad, I revert each one, newest first, or use `git revert --no-commit A^..B` and make one commit. If the bad change came in as a merge, `git revert -m 1 <merge>` undoes it relative to the first parent. The revert's message, `Revert "..."` with `This reverts commit <sha>.`, makes the undo easy to find later.

## Follow-ups
### The fix is ready the next day. Do you revert the revert, or cherry-pick the original?
Either restores the change. Reverting the revert keeps the history explicit: put the change back, then add the fix on top. For a reverted *merge*, reverting the revert matters, because merging the branch again would not bring the original commits back.

### When is a force push acceptable?
On a branch only you use, or with the team's agreement, using `--force-with-lease`, so the push fails if someone else has pushed since your last fetch.

## Sources
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q22, Q29) ; https://www.git-tower.com/learn/git/faq/git-interview-questions ; https://github.blog/open-source/git/how-to-undo-almost-anything-with-git/
- https://git-scm.com/docs/git-revert#_description
- https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number
- https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril
- https://git-scm.com/docs/git-push#_note_about_fast_forwards
- https://git-scm.com/docs/howto/revert-a-faulty-merge
