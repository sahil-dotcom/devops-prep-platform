---
id: git-merge-strategies
track: git
level: senior
title: "Retire a branch as merged with none of its code; let a vendor drop win conflicts. Which merge commands?"
---
Two jobs. First, you are retiring the `release/1.x` maintenance branch: `main` must record it as merged, but none of its code may come in. Second, you are taking a new drop of a vendored library from `vendor/2026-12`: the vendor's version should win every conflict, but your non-conflicting local patches must stay. Which merge commands do you use, and why?

## Key points
- Retiring 1.x: `git merge -s ours release/1.x` creates a merge whose tree is exactly `main`, ignoring everything the other branch changed.
- Vendor drop: `git merge -X theirs vendor/2026-12` runs the normal merge and only resolves conflicting hunks in the vendor's favour; non-conflicting changes from both sides stay.
- `-s ours` (a strategy) and `-X ours` (an option of the default strategy) are different things, and there is no `-s theirs`.
- `ort` is the default strategy for two branches since Git 2.34; `octopus` is used for more than two and stops on conflicts that need manual work.
- The `subtree` strategy (or `-X subtree=<path>`) handles a project merged into a subdirectory.

## Model answer
For the retirement, `git merge -s ours release/1.x`. The `ours` *strategy* does not merge content at all. It creates a merge commit with both parents whose tree is exactly the current `main`. History now shows `release/1.x` as merged, so `git branch --merged` lists it and later merges of that branch bring nothing, yet not one line of its code arrives. That is what it is designed for: superseding an old line of development.

For the vendor drop, I want the opposite: a real merge, with only the conflicts decided automatically. `git merge -X theirs vendor/2026-12` runs the normal `ort` merge. Wherever only one side changed something, that change is kept, so my local patches to untouched parts survive. Only the hunks where both sides changed the same lines are resolved in the vendor's favour. I still review the result: a conflict resolved automatically can silently drop a patch I needed, so `git diff ORIG_HEAD` and the tests matter. If the library lives in a subdirectory and the vendor branch has it at its root, `-X subtree=libs/vendorlib` (or the `subtree` strategy) shifts the paths to match.

The names are easy to mix up, and interviewers like that. `-s ours` is a whole strategy that ignores the other side completely. `-X ours` and `-X theirs` are options to the default `ort` strategy that only pick a side for conflicting hunks. There is no `-s theirs` strategy. To make another branch win completely, check it out, merge `main` into it with `-s ours`, then fast-forward `main` to the result. `ort` has been the default since Git 2.34, and `octopus` is chosen automatically when merging more than two branches, refusing anything that needs manual resolution.

## Follow-ups
### A change was made on both branches and later reverted on one. Why is it in the merge result?
A three-way merge compares only the two tips and their merge base, not the individual commits. On the side where it was made and reverted, the file looks unchanged since the base, so the other side's change wins without a conflict.

### When is an octopus merge useful?
To integrate several independent topic branches in one merge commit, for example a batch of small fixes, as long as none of them conflict.

## Sources
- Adapted from: https://github.com/bregman-arie/devops-exercises/blob/master/topics/git/README.md
- https://git-scm.com/docs/git-merge#_merge_strategies
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc
