---
id: git-long-lived-branch
track: git
level: senior
title: "A three-month-old feature branch touches the same files as `main` and must land this sprint."
---
`feature/payments-v2` has lived for three months. It is hundreds of commits behind `main` and touches many of the same files. Product wants it in this sprint. How do you integrate it safely?

## Key points
- Integrate in steps, not one big bang: merge `main` into the branch now and regularly, with tests each time, so each conflict set stays small.
- Turn on `rerere.enabled` so a conflict resolved once is replayed automatically on later merges and rebases.
- Prefer merge over rebase for a long-lived shared branch: rebasing hundreds of commits rewrites everyone's base and repeats conflicts commit by commit.
- Understand each conflict: `git log --merge`, `merge.conflictStyle=zdiff3` to see the base, and `git diff <merge-base> main -- <file>` for what `main` changed.
- `ort`, the default strategy, handles renames; `-X ours` and `-X theirs` pick sides blindly, so use them only for files with a clear owner.
- Land it on `main` with `--no-ff`, so the whole feature can be reverted with one `git revert -m 1`.

## Model answer
The risk is one huge merge at the end, with hundreds of conflicts resolved in a hurry. So I turn it into several small integrations. First I enable `rerere.enabled=true` (for everyone working on the branch). Git then records how each conflict was resolved and replays the resolution if the same conflict appears again, which happens a lot when merging repeatedly or testing a merge and then redoing it.

Then I merge `main` into the feature branch, starting now, and in steps if needed: first up to a commit from a month ago, then two weeks ago, then today. Each step gets resolved and tested on its own. I prefer merging over rebasing here. Rebasing hundreds of commits replays every one of them against the new `main`, can stop on the same conflict many times, and rewrites a branch other people work on. For each conflict I look at intent, not just text. `git log --merge -p -- <file>` shows the commits on both sides touching that file, `merge.conflictStyle=zdiff3` adds the base version to the markers, and `git diff $(git merge-base HEAD main) main -- <file>` shows what `main` changed since the branch started. The default `ort` strategy handles renames on either side. `-X ours` or `-X theirs` is fine for generated files or files one team owns, never as a blanket answer.

When the branch is current with `main` and green, the final merge into `main` is small. I make it with `--no-ff` (or a merge PR), so the feature is one merge commit, and `git revert -m 1` can back the whole thing out if production disagrees. Better still is having it behind a feature flag, so it can be merged dark and switched on separately. For next time: merge `main` in weekly, or split the work into smaller PRs that land continuously.

## Follow-ups
### The merge applied cleanly, but the feature is broken. How?
A three-way merge works on text, not meaning. One side renamed a function while the other added a new call to the old name, and both changes merged without a conflict. Only the build and the tests catch that, which is why every integration step is tested.

### When would you rebase instead?
When the branch is personal and its commits are clean and few. Then a rebase gives a linear history and `rerere` helps with repeated conflicts.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q1) ; https://www.adaface.com/blog/git-interview-questions
- https://git-scm.com/book/en/v2/Git-Branching-Branching-Workflows
- https://git-scm.com/docs/git-rerere#_description
- https://git-scm.com/book/en/v2/Git-Tools-Rerere
- https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril
- https://git-scm.com/docs/git-log#Documentation/git-log.txt---merge
- https://git-scm.com/docs/git-merge#_how_conflicts_are_presented
- https://git-scm.com/docs/git-merge#_merge_strategies
- https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---no-ff
- https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number
