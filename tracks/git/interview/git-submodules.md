---
id: git-submodules
track: git
level: senior
title: "A teammate updated a submodule, but your build uses old code and CI fails with 'reference is not a tree'."
---
Your service includes the shared library `libs/auth` as a Git submodule. A teammate says "I updated the `libs/auth` submodule", but after `git pull` your build still uses the old code. CI sometimes fails with `fatal: reference is not a tree`. Explain what is happening, and decide whether you would keep submodules.

## Key points
- The superproject records a gitlink: one exact commit of the submodule. `git pull` updates that pointer but does not move the submodule's checkout.
- `git submodule update --init --recursive` checks out the recorded commit; `submodule.recurse=true` makes `pull` and `switch` do it.
- "Reference is not a tree" usually means the superproject points at a submodule commit that was never pushed to the submodule's repository.
- `git push --recurse-submodules=check` (or `on-demand`) stops a push of the superproject that points at unpushed submodule commits.
- If the submodule's URL changes in `.gitmodules`, existing clones need `git submodule sync`.
- Alternatives: `git subtree` (the code is copied into a normal directory, no extra steps for consumers) or a real package dependency; submodules suit pinning an independently released project.

## Model answer
A submodule is not a copy of the library in your tree. The superproject stores a gitlink, which records one exact commit of the submodule repository, plus its URL in `.gitmodules`. When my teammate "updated the submodule", they checked out a newer commit inside `libs/auth` and committed the new gitlink. My `git pull` fetched that commit of the superproject and changed the recorded pointer, but Git does not move the submodule's own checkout on pull by default. `git status` shows `libs/auth` as modified (new commits), and the build uses whatever is checked out. The fix is `git submodule update --init --recursive`, and setting `submodule.recurse=true` makes `pull`, `switch` and friends update submodules automatically.

The CI error is the other half. `reference is not a tree` usually means the superproject records a submodule commit that CI cannot fetch. Typically the teammate committed and pushed the superproject, but never pushed the commit inside `libs/auth` to the library's own repository. It exists only on their laptop. `git push --recurse-submodules=check` refuses such a push, and `on-demand` pushes the submodule first. Setting `push.recurseSubmodules=check` makes it the default. If `.gitmodules` changes a URL, existing clones also need `git submodule sync`.

Would I keep submodules? They fit when the dependency is a separate project with its own releases and we deliberately pin exact versions. For a library several teams change all the time, they add friction on every pull, switch and CI job. Then `git subtree` (the library's code lives in a normal directory, and consumers need no extra commands) or, usually best, publishing `libs/auth` as a versioned package is simpler. I would decide by how often it changes together with the service.

## Follow-ups
### How do you make CI fast with submodules?
`git clone --recurse-submodules --shallow-submodules`, or `git submodule update --init --depth 1 --jobs 8`, and for a partial clone `git clone --filter=blob:none --recurse-submodules --also-filter-submodules`. The CI system's "checkout submodules" option usually maps onto these.

### How do you update a submodule to the library's latest `main` on purpose?
`git submodule update --remote libs/auth` (with the branch set in `.gitmodules`), review the diff of what changed, then commit the new gitlink like any other change.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q24) ; https://www.git-tower.com/learn/git/faq/git-interview-questions
- https://git-scm.com/docs/gitsubmodules#_description
- https://git-scm.com/docs/git-submodule#_commands
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---recurse-submodulescheckon-demandonlyno
- https://github.com/git/git/blob/master/contrib/subtree/git-subtree.adoc
- https://git-scm.com/docs/git-clone#_options
