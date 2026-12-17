---
id: cicd-cache-scope
track: cicd
level: intermediate
title: Some jobs on a branch get cache hits and others say "cache not found"
---
On a feature branch, some jobs restore the dependency cache and others log "cache not found", even though they install the same dependencies. Pull requests never seem to reuse each other's caches either. Explain what is going on.

## Key points
- A run restores caches from its own branch and the default branch; PRs also from the base branch; never from sibling or child branches.
- Caches written by PR runs are scoped to `refs/pull/<n>/merge` and only that PR can restore them.
- Keys differ if they include `runner.os`, matrix values or a different lockfile.
- Entries unused for 7 days are evicted, and the least recently used go first at the 10 GB limit.
- Restore keys match by prefix, most recent first.
- Keys longer than 512 characters fail.

## Model answer
Two things decide a cache hit: which caches the run is allowed to see, and whether a key matches.

Scope first. A run can restore caches created on its own branch and on the default branch. A pull request run can also restore caches from its base branch. It can never restore from a sibling branch or a child branch. And a cache saved by a pull request run is scoped to `refs/pull/<n>/merge`, so only later runs of that same PR can use it; that is why PRs never share with each other.

Then the key. The lookup tries the exact `key`, then each `restore-keys` entry as a prefix, newest cache first. Jobs that "install the same dependencies" often still build different keys: one includes `runner.os` and runs on Windows, one includes a matrix value such as the Python version, or one hashes a different lockfile. Those are separate caches, and the first run of each misses. A key over 512 characters fails outright.

Finally eviction. A cache nobody restores for 7 days is deleted, and when the repo goes over 10 GB the least recently used entries go first. A busy repo with many large keys can evict the cache a quieter job needed.

So I would print the key in each job, check which branch each run is on, and look at the repo's cache list to see what exists and how big it is.

## Follow-ups
### How do you warm caches for PRs?
Save them from a `push` to the default branch, because every branch and every PR can read the default branch's caches.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/caching-dependency-optimization/ ; https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#restrictions-for-accessing-a-cache
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#cache-key-matching
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#usage-limits-and-eviction-policy
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#input-parameters-for-the-cache-action
