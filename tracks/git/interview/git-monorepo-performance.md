---
id: git-monorepo-performance
track: git
level: senior
title: "The monorepo is 20 GB: CI clones take 9 minutes and `git status` takes seconds. Fix both."
---
The company monorepo has reached 20 GB. CI clones take 9 minutes per job, and developers complain that `git status` takes several seconds. Propose fixes for both, and say how you would decide between them.

## Key points
- Measure first: what is big, the history, a few huge blobs, or the number of files? `git count-objects -vH`, and `git rev-list --objects --all` piped to `git cat-file --batch-check` to find the largest blobs.
- CI that builds once and discards the checkout: a shallow clone (`--depth 1`) or a treeless clone (`--filter=tree:0`); jobs that need history use a blobless clone (`--filter=blob:none`).
- Sparse checkout in cone mode so each job checks out only its directories; better still, a persistent clone or cache on the runner that only fetches.
- Developers: `scalar clone`, or on existing clones `git maintenance start`, `core.fsmonitor=true`, `core.untrackedCache=true`, `feature.manyFiles=true`.
- The commit-graph (with changed-path filters) and multi-pack-index speed up history walks and object lookup.
- If the size comes from large binaries in history, moving them out needs a history rewrite (`git filter-repo --strip-blobs-bigger-than`): a coordinated, breaking change.

## Model answer
I start by finding out what "big" means, because the fixes differ. `git count-objects -vH` gives the pack size. `git rev-list --objects --all | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)'`, sorted by size, lists the largest blobs: often a few committed binaries or datasets. The file count in `git ls-files | wc -l` explains slow `git status`, because status has to check every tracked file in the working tree.

For CI, the clone is the cost, and most jobs need little of it. A job that builds and throws the checkout away can use `--depth 1`, or a treeless partial clone (`--filter=tree:0`), which fetches trees and blobs only for what is checked out. Jobs that need history, such as `git describe` or diffs against `main`, use a blobless clone (`--filter=blob:none`): all commits and trees, with blobs fetched on demand. Add `git sparse-checkout set services/payments libs/common` in cone mode so a job materialises only its directories. Biggest win of all: keep a persistent clone or cache on the runners and `git fetch` into it, so a job downloads minutes of changes instead of the whole history.

For developers, `scalar clone` sets all of this up: a blobless clone, sparse checkout, and background maintenance. On existing clones, `git maintenance start` schedules prefetch, commit-graph and incremental repacks. `core.fsmonitor=true` lets the built-in file system monitor tell Git which files changed, instead of Git scanning them. `core.untrackedCache=true` caches the untracked-file scan, and `feature.manyFiles=true` turns on index settings meant for large trees. The commit-graph with changed-path Bloom filters speeds up `log` and `blame` on paths, and the multi-pack-index speeds up object lookup across many packs. If the size really comes from binaries in history, the only real fix is removing them with `git filter-repo --strip-blobs-bigger-than` and storing them elsewhere, which is a history rewrite with all its coordination, so I treat it as a project, not a quick fix.

## Follow-ups
### Why are shallow clones discouraged for developers?
They limit what works (history, `blame`, merges with old branches) and make later fetches more expensive for the server. Blobless clones are the usual recommendation for developer machines, and shallow clones for one-off CI builds.

### Would you split the monorepo instead?
Only for organisational reasons, not for Git performance alone. Partial clone, sparse checkout and maintenance usually solve the performance problem without giving up atomic cross-project changes.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q16) ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/git/README.md ; https://github.blog/open-source/git/get-up-to-speed-with-partial-clone-and-shallow-clone/
- https://git-scm.com/docs/git-count-objects
- https://git-scm.com/docs/git-cat-file#_options
- https://git-scm.com/docs/git-clone#_options
- https://git-scm.com/docs/git-sparse-checkout#_description
- https://git-scm.com/docs/scalar#_description
- https://git-scm.com/docs/git-maintenance#_subcommands
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-featuremanyFiles
- https://git-scm.com/docs/git-commit-graph
- https://git-scm.com/docs/git-multi-pack-index
- https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt
