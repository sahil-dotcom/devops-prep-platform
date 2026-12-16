---
id: git-merge-conflict-resolve
track: git
level: beginner
title: "Git stops a merge with a conflict in `nginx.conf`. Walk me through resolving it."
fromLab: git-merge-conflict
---
You run `git merge feature/rate-limit` on `main`, and Git stops: `CONFLICT (content): Merge conflict in nginx.conf`. Walk me through what you do, from that message to a finished merge.

## Key points
- `git status` lists the unmerged paths; the file holds `<<<<<<<`, `=======` and `>>>>>>>` markers around both versions.
- Git has already merged the parts that did not overlap; only the overlapping hunks need a decision.
- Edit the file to the correct result, `git add` it to mark it resolved, then `git commit` (or `git merge --continue`).
- `git checkout --ours` or `--theirs <path>` takes one side whole, which drops the other side's change.
- `git merge --abort` returns to the state before the merge.
- Test the result (here `nginx -t`) before committing: a textually clean merge can still be wrong.

## Model answer
First, `git status`. It says I am in the middle of a merge, and lists `nginx.conf` under unmerged paths. Git has already applied every change that did not overlap. It stopped only on the hunks where both branches changed the same lines, and it wrote those into the file between markers. `<<<<<<< HEAD` to `=======` is my side, `main`. `=======` to `>>>>>>> feature/rate-limit` is theirs. Setting `merge.conflictStyle=zdiff3` also shows the common ancestor's version, which helps when it is unclear who changed what.

Then I decide what the correct file is. Usually that is both changes combined, not one side. Here, `main`'s new upstream port plus the feature's `limit_req` line. I edit the file, delete the markers, and check it: `nginx -t` for nginx, and in general the tests. Then `git add nginx.conf` marks it resolved, and `git commit` (or `git merge --continue`) creates the merge commit with both parents. `git diff --cached` before committing shows exactly what the merge brings into `main`.

`git checkout --ours nginx.conf` or `--theirs` takes one side wholesale. That is right only when one version really should win entirely. And if the conflict turns out bigger than expected, `git merge --abort` puts everything back as it was before the merge.

## Follow-ups
### How do you see what each side changed in that file?
`git log --merge -p -- nginx.conf` shows the commits on both sides that touch the conflicted file. `git diff` during the conflict shows a combined diff against both parents.

### Why not abort, apply the change by hand and commit normally?
You lose the merge commit, so Git does not know the branch was merged. The next merge of that branch would conflict on the same lines again.

## Sources
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q11) ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/git/README.md ; https://www.adaface.com/blog/git-interview-questions
- https://git-scm.com/docs/git-merge#_how_conflicts_are_presented
- https://git-scm.com/docs/git-merge#_how_to_resolve_conflicts
- https://git-scm.com/docs/git-checkout#_options
- https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---abort
- https://git-scm.com/docs/git-log#Documentation/git-log.txt---merge
