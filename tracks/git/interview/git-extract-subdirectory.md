---
id: git-extract-subdirectory
track: git
level: senior
title: "`services/billing` must leave the monorepo as its own repository, with its full history."
---
A team is being spun out, and `services/billing` in the monorepo must become its own repository, with its full history, while the monorepo carries on. How do you do it safely?

## Key points
- Work in a fresh clone: `git filter-repo --subdirectory-filter services/billing` keeps only that directory's history and moves it to the root.
- filter-repo refuses to run outside a fresh clone unless forced, to protect local-only work.
- `--subdirectory-filter <dir>` keeps only history under that path; code that lived elsewhere before it moved there needs its old paths kept too, with more `--path` and `--path-rename` options.
- Alternative from Git's contrib: `git subtree split -P services/billing -b billing-only`, which also allows syncing in both directions later.
- Push the result to the new remote; then remove the directory from the monorepo with a normal commit, not a rewrite.

## Model answer
I would never do this in my working clone. I make a fresh clone (`git clone --no-local` or a mirror) purely for the extraction. `git filter-repo` checks for this: it refuses to run on a repository that does not look like a fresh clone, unless forced, because a rewrite there could destroy local branches or stashes.

In that clone, `git filter-repo --subdirectory-filter services/billing` rewrites the history to keep only commits that touched `services/billing`, with their changes to that directory, and makes the directory the new root. Commits that touched nothing there disappear, and the rest get new hashes. One trap: the filter is equivalent to keeping the path `services/billing/` and renaming it to the root. If the billing code lived at `billing/` before a reorganisation two years ago, that older history is dropped. I check with `git log --follow` on key files in the monorepo, and add `--path billing/ --path-rename billing/:` for the old location. Then I check the result: the file tree matches the monorepo's `services/billing`, and `git log` reaches back to the first billing commit. Then I add the new remote and push all branches and tags the team needs.

`git subtree split -P services/billing -b billing-only` is the alternative from Git's contrib directory. It produces a branch with only that directory's history, and the subtree tool can later push and pull changes between the two repositories, if both sides keep developing for a while. Finally, in the monorepo, I remove the directory with an ordinary `git rm -r services/billing` commit, and leave a pointer to the new repository. The monorepo's own history is not rewritten, so nobody else is disrupted.

## Follow-ups
### Why not `git filter-branch --subdirectory-filter`?
It works, but it is slow on large histories and has many pitfalls that its own manual warns about. The Git project recommends filter-repo instead.

### How do the spun-out team keep working on open branches?
Run the same filter on those branches in the extraction clone, before pushing, so they carry over. Branches created later in the monorepo can be moved with `git subtree split`, or by applying patches from `git format-patch --relative`.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q25)
- https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt
- https://github.com/git/git/blob/master/contrib/subtree/git-subtree.adoc
- https://git-scm.com/docs/git-rm#_description
- https://git-scm.com/docs/git-filter-branch#_warning
