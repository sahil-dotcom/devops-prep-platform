---
id: git-amend-last-commit
track: git
level: beginner
title: "Your last commit has a typo in its message and is missing a file."
---
You just committed, then noticed the message says "Fix tiemout" and you forgot to add `config/timeouts.yaml`. The commit is not pushed. Fix both, and tell me what actually happens to the commit.

## Key points
- `git add config/timeouts.yaml && git commit --amend` adds the file and lets you fix the message in one step.
- Amend does not edit the commit: it replaces it with a new commit with a new hash.
- The old commit stays reachable through the reflog for a while.
- To undo the commit but keep its changes: `git reset --soft HEAD~1` (staged) or `--mixed` (unstaged).
- Only amend unpushed commits; after a push, amending means a force push that rewrites shared history.

## Model answer
`git add config/timeouts.yaml`, then `git commit --amend`. The editor opens with the old message, I correct it to "Fix timeout", and the new commit contains both the original changes and the added file. `git commit --amend -m "Fix timeout"` does it without the editor, and `--no-edit` keeps the message when only the content changes.

Commits are immutable, so amend does not change the old commit. It builds a new one with the same parent and points the branch at it. The hash changes. The old commit still exists, and `git reflog` shows it, so a bad amend can be undone with `git reset --soft HEAD@{1}`.

If I wanted to rethink the commit entirely, `git reset --soft HEAD~1` removes it and leaves its changes staged, and `--mixed` (the default) leaves them unstaged. All of this is fine because the commit is local. Once pushed, amending creates a commit that conflicts with what others have, and publishing it needs a force push. On a shared branch I would fix it with a new commit instead.

## Follow-ups
### How do you fix a commit three commits back?
`git commit --fixup=<sha>` records the change, and `git rebase -i --autosquash <sha>~1` folds it into that commit. Alternatively, mark the commit `edit` or `reword` in an interactive rebase.

### You amended by mistake and lost the previous version. How do you get it back?
`git reflog` lists the commit before the amend. `git reset --soft HEAD@{1}` puts the branch back on it, keeping the amended content staged.

## Sources
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q17) ; https://github.blog/open-source/git/how-to-undo-almost-anything-with-git/
- https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---amend
- https://git-scm.com/docs/git-reflog#_description
- https://git-scm.com/docs/git-reset#_options
- https://git-scm.com/book/en/v2/Git-Basics-Undoing-Things
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash
