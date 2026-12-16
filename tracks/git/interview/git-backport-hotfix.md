---
id: git-backport-hotfix
track: git
level: intermediate
title: "`release/2.4` needs one fix from `main`, but not the other 30 commits."
fromLab: git-cherry-pick-hotfix
---
Production runs `release/2.4`, cut from `main` a month ago. The fix for incident INC-4812 has just been merged to `main`, along with 30 other commits since the release was cut. Only the fix may ship today. How do you get it onto the release branch?

## Key points
- `git switch release/2.4 && git cherry-pick -x <fix-sha>` applies only that change, as a new commit.
- `-x` records "(cherry picked from commit ...)", so the backport can be traced to the original.
- A multi-commit fix: `git cherry-pick A^..B` (inclusive range); a fix that arrived as a merge: `-m 1`.
- Verify the scope: `git log --oneline origin/release/2.4..release/2.4` shows exactly one new commit.
- Long term: fix on the oldest supported branch and merge forward, so `git branch --contains` answers "where is this fix?".
- Tag the patch release with an annotated tag, `git tag -a v2.4.1`.

## Model answer
Merging `main` would bring all 30 commits, untested features included. Cherry-pick copies just one change. On `release/2.4`, `git cherry-pick -x <fix-sha>` takes that commit's diff, applies it, and commits it with the original message plus a line `(cherry picked from commit <sha>)`. The new commit has a different hash, because its parent is different, but the same patch. The `-x` line is what lets someone in an incident review trace the release commit back to the reviewed fix on `main`.

If the fix was several commits, `git cherry-pick A^..B` picks the range, inclusive of `A`. If it arrived as a merge commit, `git cherry-pick -m 1 <merge>` takes the merge's changes relative to its first parent. Then I check the scope before pushing. `git log --oneline origin/release/2.4..release/2.4` must show exactly one new commit, and `git show` must touch only the files the fix touched. Then I run the release branch's tests, push, and tag the patch with `git tag -a v2.4.1 -m "..."`.

Longer term, cherry-picking forward and back makes it hard to answer "which releases have this fix?". A common alternative is to fix on the oldest supported branch and merge it forward into newer branches and `main`. `git branch --contains <sha>` then answers that question directly. If you do cherry-pick, `git cherry -v release/2.4 main` lists which changes on `main` have an equivalent commit on the release branch.

## Follow-ups
### The cherry-pick conflicts because the code moved on `main`. What now?
Resolve it as in a merge, `git add`, then `git cherry-pick --continue`, and keep the `-x` line. If the fix depends on earlier refactors, either backport those too or write a release-specific fix, and say so in the message.

### Why fix on `main` first rather than on the release branch?
Otherwise the fix can be lost: the next release is cut from `main`, and if the fix only lives on `release/2.4`, the bug comes back.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q3) ; https://www.adaface.com/blog/git-interview-questions
- https://git-scm.com/docs/git-cherry-pick#_description
- https://git-scm.com/docs/git-cherry-pick#_options
- https://git-scm.com/docs/gitrevisions#_specifying_ranges
- https://git-scm.com/docs/git-log#_description
- https://git-scm.com/docs/git-branch#Documentation/git-branch.txt---containscommit
- https://git-scm.com/book/en/v2/Git-Branching-Branching-Workflows
- https://git-scm.com/docs/git-tag#_description
- https://git-scm.com/docs/git-cherry-pick#_sequencer_subcommands
