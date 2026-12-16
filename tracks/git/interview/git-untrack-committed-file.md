---
id: git-untrack-committed-file
track: git
level: beginner
title: "You committed `config/.env` and only then noticed it should be ignored."
fromLab: git-first-repo
---
You committed `config/.env`, which holds your local database credentials, and only afterwards added `config/.env` to `.gitignore`. Git still shows the file as tracked. Nothing is pushed yet. What is going on, and how do you fix it?

## Key points
- `.gitignore` only affects untracked files; a pattern does not stop Git tracking a file that is already committed.
- `git rm --cached config/.env` removes it from the index but keeps it on disk; then commit with the ignore rule.
- Because it is unpushed, `git commit --amend` (if it was the last commit) or `git rebase -i` removes it from history entirely.
- `git check-ignore -v config/.env` proves the new rule matches.
- Had it been pushed with real credentials, a new commit is not enough: rotate the credentials and rewrite history.

## Model answer
`.gitignore` tells Git which *untracked* files to leave out of `git status` and `git add`. It has no effect on files Git already tracks. Once `config/.env` is in a commit, Git keeps tracking it whatever the ignore file says.

To stop tracking it but keep my local copy, I run `git rm --cached config/.env`. That removes it from the index, the next commit, and leaves the working file alone. With the pattern in `.gitignore`, `git check-ignore -v config/.env` shows which rule matches, and `git status` stops listing it.

That alone leaves the file in the commit where it was added. Because nothing is pushed, I can remove it from history too. If it was the last commit, `git rm --cached` plus `git commit --amend` rewrites that commit without the file. If it was further back, `git rebase -i` with `edit` on that commit does the same. After a push it would be a different job: rotate the credentials first, then rewrite the published history with a tool like `git filter-repo`, and coordinate with everyone who cloned.

## Follow-ups
### How do you make sure nobody commits `.env` again?
A tracked `.gitignore` entry and a `pre-commit` hook give fast local feedback. Client hooks can be skipped with `--no-verify`, though, so a server-side `pre-receive` check or a CI secret scan is what actually enforces it.

### What is a good pattern for per-developer config, then?
Commit a template such as `.env.example`, ignore the real `.env`, and have the app read the real values from the environment.

## Sources
- Asked in: https://www.git-tower.com/learn/git/faq/git-interview-questions
- https://git-scm.com/docs/gitignore#_description
- https://git-scm.com/docs/git-rm#Documentation/git-rm.txt---cached
- https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---amend
- https://git-scm.com/docs/git-rebase#_interactive_mode
- https://git-scm.com/docs/git-check-ignore
- https://git-scm.com/docs/githooks#_pre_commit
