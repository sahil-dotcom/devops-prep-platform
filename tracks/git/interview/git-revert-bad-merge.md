---
id: git-revert-bad-merge
track: git
level: intermediate
title: "Yesterday's merge of a feature caused an outage. Back it out, and plan how it lands again."
fromLab: git-revert-merge-and-remerge
---
Yesterday `feature/new-checkout` was merged into `main` with a merge commit and deployed. It caused a production outage. More commits have landed on `main` since, and everyone has pulled. Back the feature out now, and explain how the fixed feature will get merged again later.

## Key points
- `git revert -m 1 <merge-sha>`: `-m 1` names the first parent, `main` before the merge, as the mainline to keep.
- The revert undoes the merge's changes, not its history: Git still sees the feature's commits as merged.
- Merging the fixed branch again later brings only the new commits; revert the revert first to restore the original ones (or rebase the feature to new commits).
- Do not `reset` and force-push `main`: everyone has pulled it, and the deploy pipeline has recorded those hashes.
- If later commits touched the same code, the revert can conflict: resolve, then `git revert --continue` (or `--abort`).

## Model answer
A merge commit has two parents, so "undo this commit" is ambiguous until I say which side to keep. `git revert -m 1 <merge-sha>` keeps parent 1, the `main` side, and creates a new commit that removes everything the feature branch brought in. It goes out as a normal push, and production can deploy without the feature in minutes. I would not reset `main` and force-push: everyone has pulled it, and the hashes are already recorded by CI and the deploy system.

The trap is what happens next. The revert removes the merge's *changes* but not the *history*. Git still considers the feature's commits part of `main`. When the team fixes the bug on `feature/new-checkout` and merges it again, Git brings in only the commits made after the first merge. The original code stays reverted, and the result is a half-feature or a conflict. Git's documentation describes exactly this case in "How to revert a faulty merge".

So the plan for re-landing is to revert the revert first, `git revert <revert-sha>`, which restores the original code as a new commit, and then merge the branch, which now adds only the fix. The other route is to recreate the feature as new commits with `git rebase --no-ff`, so Git no longer sees them as already merged. That suits a branch nobody else shares. Either way, the re-merge goes through review and the tests that were missing the first time.

## Follow-ups
### How do you tell parent 1 from parent 2?
`git log -1 --format=%P <merge>` lists the parents in order. The first is the branch you were on when you merged, normally `main`.

### Could you have avoided the revert being needed?
A feature flag lets you switch the feature off without touching Git at all. Merging with `--no-ff` is what made a clean one-commit revert possible in the first place.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q27) ; adapted from https://hackr.io/blog/git-interview-questions (Q39)
- https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number
- https://git-scm.com/docs/howto/revert-a-faulty-merge
- https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril
- https://git-scm.com/docs/git-revert#_sequencer_subcommands
- https://git-scm.com/docs/git-log#_pretty_formats
