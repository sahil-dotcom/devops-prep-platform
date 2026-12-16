---
id: git-deploy-pull-fails
track: git
level: intermediate
title: "The deploy script's `git pull` fails with 'local changes would be overwritten'. Make deploys reliable."
---
A deploy script on a VM runs `cd /srv/app && git pull` and restarts the service. Today it failed with "Your local changes to the following files would be overwritten by merge". What happened, and how do you make deploys reliable?

## Key points
- Someone edited tracked files on the host; `git status --porcelain` in the script detects that drift before deploying.
- Deploy an exact revision, not "whatever pull merges": `git fetch origin && git checkout --detach <tag-or-sha>`, or `git reset --hard origin/main` on a host that must hold no local state.
- If the script pulls at all, `git pull --ff-only`, so the host never creates merge commits.
- `git clean -ndx` shows untracked and ignored leftovers; `-fdx` removes them, so runtime data must live outside the checkout.
- Per-host config belongs outside the repository or in an ignored file, never as edits to tracked files.

## Model answer
Someone, maybe during an incident, edited a tracked file directly on the server: a config value or a quick patch. `git pull` is a fetch plus a merge, and Git refuses to merge over uncommitted changes rather than lose them. The script fails, and worse, it was never clear what code the host was running.

A deploy should set the checkout to one exact, known revision. The script does `git fetch origin --tags`, then `git checkout --detach v2.4.1`, or a specific SHA from the pipeline. On a host that must hold no local state at all, `git reset --hard <sha>` followed by `git clean -fdx` discards any local edits and leftovers. Before doing that, the script runs `git status --porcelain`. If it prints anything, it logs or alerts with the diff, so a hand-made hotfix is noticed instead of silently thrown away. If the script must use pull, `git pull --ff-only` ensures the server never creates a merge commit of its own.

The root cause is state that does not belong in the checkout. Host-specific settings go into environment variables, a config file outside the repository, or an ignored file. Logs and uploads go outside the working tree too, so `git clean -fdx` can never delete them. Then the checkout on the server is disposable, which is what makes the deploy repeatable.

## Follow-ups
### Why is shipping `git archive` of a tag, or a built artifact, often better than a checkout on the server?
No `.git` on the host means nothing can drift and nothing to protect. The artifact is exactly the tree of the tag, built and tested once, and promoted unchanged.

### How do you find out what the edit on the server was before you discard it?
`git diff` and `git status` on the host. Save the output with the alert, so the change can be reviewed and committed properly if it was needed.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q19)
- https://git-scm.com/docs/git-status#Documentation/git-status.txt---porcelainversion
- https://git-scm.com/docs/git-fetch#_description
- https://git-scm.com/docs/git-switch#_options
- https://git-scm.com/docs/git-reset#_options
- https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---ff-only
- https://git-scm.com/docs/git-clean#_options
- https://git-scm.com/docs/gitignore#_description
- https://git-scm.com/docs/git-archive#_description
