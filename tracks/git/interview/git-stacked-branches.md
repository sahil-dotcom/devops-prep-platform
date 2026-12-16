---
id: git-stacked-branches
track: git
level: senior
title: "Review feedback changes the bottom of three stacked PR branches. Update the whole stack."
---
You have three stacked PR branches: `api-1` is based on `main`, `api-2` on `api-1`, and `api-3` on `api-2`. Review feedback means changing a commit in `api-1`. Update the whole stack in one go, and show reviewers what changed.

## Key points
- Make the change with `git commit --fixup=<sha>` on top of `api-3`, then `git rebase -i --autosquash --update-refs main` from `api-3`.
- `--update-refs` (Git 2.38+) also moves `api-1` and `api-2`, because they point at commits in the rebased range; branches checked out in another worktree are not moved.
- Without it, each branch needs its own `git rebase --onto`, using its old base.
- Push all three with `--force-with-lease --force-if-includes`, and `--atomic` so they update together or not at all.
- `git range-diff` per branch shows reviewers the old series against the new one.
- `rebase.updateRefs=true` makes `--update-refs` the default.

## Model answer
I check out the top of the stack, `api-3`, and make the fix there: `git commit --fixup=<sha-of-the-api-1-commit>`. Then `git rebase -i --autosquash --update-refs main`. `--autosquash` moves the fixup commit right after its target and marks it `fixup`. `--update-refs` adds `update-ref` lines to the todo for every local branch that points at a commit in the range, here `api-1` and `api-2`. When the rebase finishes, all three branches point at their rewritten commits, in one operation. The todo list shows those lines, so I can see exactly which branches will move. Setting `rebase.updateRefs=true` makes this the default.

Before Git 2.38, or without the option, this took one rebase per branch: rebase `api-1` with the fix, then `git rebase --onto api-1 <old-api-1> api-2`, then the same for `api-3`, each time remembering the old base. It is easy to get wrong, which is why `--update-refs` exists. One caveat: a branch checked out in another worktree is not updated.

Then I publish all three. They were rewritten, so `git push --force-with-lease --force-if-includes origin api-1 api-2 api-3`, with `--atomic` so either all three refs update or none do, and reviewers never see a half-updated stack. For the reviewers, `git range-diff main <old-api-1> api-1` (the old tips are in the reflog, `api-1@{1}`) shows the old and new versions of the series side by side, commit by commit, so they review only what changed.

## Follow-ups
### `api-1` gets squash-merged into `main`. How do you move `api-2`?
`git rebase --onto main api-1 api-2` replays only the commits after the old `api-1` onto `main`. The squash commit's content is already there, so the old `api-1` commits must not be replayed. `--update-refs` on `api-3` can carry the rest of the stack along.

### Why not just merge `main` into each branch instead?
That works without force pushes, but every branch gains merge commits, the stack's commits stop being a clean series, and reviewers see noise. Stacked PRs are usually personal branches, where rebasing is safe.

## Sources
- Adapted from: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q11, Q12)
- https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---fixupamendrewordcommit
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---update-refs
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.38.0.adoc
- https://git-scm.com/docs/git-rebase#_transplanting_a_topic_branch_with_onto
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---atomic
