---
id: git-clean-up-branch
track: git
level: intermediate
title: "Your feature branch has 15 messy commits and `main` moved on. Clean it up before the PR."
fromLab: git-squash-branch
---
Your feature branch has 15 commits: "wip", "fix typo", "address review", "oops" and so on. Meanwhile `main` has moved on. Before you open the pull request you want a short, logical series on top of current `main`. How?

## Key points
- `git fetch` then `git rebase -i origin/main` replays the branch on the new base and opens the todo list.
- In the todo: `squash` and `fixup` fold commits, `reword` fixes a message, `drop` removes one, `edit` stops to amend or split, and lines can be reordered.
- `git commit --fixup=<sha>` while working, plus `--autosquash`, arranges the fixups for you.
- `exec` lines (or `--exec "make test"`) check that every rewritten commit still builds.
- Publish with `git push --force-with-lease`, only on a branch nobody else builds on.
- `git range-diff` shows reviewers what changed between the old and the new series.

## Model answer
`git fetch` first, so `origin/main` is current. Then `git rebase -i origin/main`. Git lists the 15 commits as a todo, oldest first. I reorder lines so related changes sit together, keep `pick` on the first commit of each logical step, and turn the noise into `fixup` (fold in, drop the message) or `squash` (fold in, edit the combined message). `reword` fixes a message, `drop` removes a commit entirely, and `edit` stops so I can amend, or split a commit with `git reset HEAD^` and several `git add -p` commits. Saving the todo replays everything on top of the new `main`. Conflicts stop the rebase, and I resolve them, `git add`, then `git rebase --continue`. `git rebase --abort` gets me out cleanly.

To keep the series honest, `git rebase -i --exec "make test" origin/main` runs the tests after every rewritten commit, so each step builds, which matters for later bisects. To avoid most of this next time, I commit review fixes with `git commit --fixup=<sha>`. `git rebase -i --autosquash` then places and marks them automatically.

The branch is now new commits with new hashes, so publishing needs a force push. `git push --force-with-lease` refuses if the remote branch moved since my last fetch, and `--force-if-includes` also guards against a background fetch. I only do this on a branch nobody else builds on. For reviewers, `git range-diff <old-tip>...HEAD` (the old tip is in `git reflog`) shows how the old series maps to the new one.

## Follow-ups
### Interactive rebase, or the hosting service's "squash and merge"?
Squash and merge gives one commit per PR with no effort, but loses the individual steps for `bisect`, `blame` and cherry-picking. A curated series keeps logical steps. Many teams squash small PRs and curate large ones.

### Why rebase onto `main` instead of merging `main` into the branch?
The PR then applies on today's `main` with no merge commit in the middle, and reviewers see only the feature's changes. For a branch others share, merging `main` in is the safer choice.

## Sources
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q30) ; https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q5)
- https://git-scm.com/docs/git-rebase#_interactive_mode
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---execcmd
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease
- https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril
- https://git-scm.com/docs/git-range-diff#_description
- https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---squash
