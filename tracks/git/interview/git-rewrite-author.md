---
id: git-rewrite-author
track: git
level: senior
title: "A contractor pushed 60 commits with a personal email. Legal wants the company address. Options?"
---
A contractor pushed 60 commits to a shared repository using their personal email address. Legal wants the company address shown on them. What are your options, what does each cost, and which do you recommend?

## Key points
- Non-destructive: a `.mailmap` file maps the old identity to the new one for `git log`, `shortlog` and `blame`, without changing any hash.
- Rewriting gives new hashes to every affected commit and all its descendants: a coordinated force push, as for any history rewrite.
- If a rewrite is required, `git filter-repo --mailmap <file>` rewrites names and emails across all history; avoid `filter-branch --env-filter`, which its own manual advises against.
- Rewritten commits lose their signatures, and signed tags on them can no longer be verified.
- Prevent repeats: per-directory identity with `includeIf "gitdir:~/work/"` in the global config, and a server-side hook that rejects unexpected email domains.

## Model answer
There are two kinds of answer: change what people see, or change the stored commits. The cheap one is a `.mailmap` file at the top of the repository, with a line such as `Jane Doe <jane@company.com> <jane.personal@example.com>`. `git log`, `git shortlog` and `git blame` then show the company identity for those commits. Nothing is rewritten, no hash changes, and nobody's clone is disrupted. Many hosting services read `.mailmap` too.

If legal needs the stored objects themselves to change, that is a history rewrite. The author email is part of each commit's content, so every one of the 60 commits gets a new hash, and so does every commit after them on every branch. In a fresh clone, `git filter-repo --mailmap my-mailmap` rewrites names and emails throughout history, using the same mailmap format. `filter-branch --env-filter` can do it too, but its documentation warns about its pitfalls and points to filter-repo. Then come the usual rewrite costs: freeze pushes, force-push all refs, everyone re-clones or rebases their open work, PR links and CI records refer to hashes that no longer exist, and any signatures on the rewritten commits are lost.

I recommend the `.mailmap`, unless there is a documented legal requirement for the objects to change. It fixes what people and tools see at zero disruption. Then prevention. Contractors' machines get `[includeIf "gitdir:~/work/"]` in their global config pointing at a file with the company identity, so every repository under `~/work` uses it automatically. A server-side `pre-receive` hook, or a push rule, rejects commits whose author email is outside the company domain.

## Follow-ups
### Does `.mailmap` change what `git log --format=%ae` prints?
No. `%ae` is the raw stored email, and `%aE` is the mailmapped one. `git log` and `shortlog` use the mailmap for their default output, `--use-mailmap` forces it elsewhere, and `git check-mailmap` shows the mapping.

### The commits were signed by the contractor. What happens if you rewrite them?
The signatures no longer match the new commit content and are dropped. If signed history matters, that is another strong reason to choose `.mailmap`.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q21)
- https://git-scm.com/docs/gitmailmap
- https://git-scm.com/book/en/v2/Git-Tools-Rewriting-History
- https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt
- https://git-scm.com/docs/git-filter-branch#_warning
- https://git-scm.com/docs/git-config#_conditional_includes
- https://git-scm.com/docs/githooks#pre-receive
