---
id: cicd-cache-vs-artifact
track: cicd
level: beginner
title: The build job makes a binary; the deploy job needs it. Cache or artifact?
---
The `build` job compiles a binary, and the `deploy` job, on another runner, has to ship that exact binary. Do you pass it with the cache or with an artifact, and why?

## Key points
- Artifacts are for job output (binaries, logs, reports) and passing files between jobs; caches are for dependencies that rarely change.
- Default artifact retention is 90 days; it can be set from 1 to 90 days for public and 1 to 400 for private repositories.
- From v4, artifacts are immutable, one name cannot be uploaded from several jobs, and hidden files are skipped by default.
- Downloading with no name fetches every artifact of the run.
- Small values (a version, an image tag) go through job outputs instead.

## Model answer
An artifact. Jobs run on separate runners, so files do not carry over on their own, and the two mechanisms are built for different things. A cache speeds up work that can always be redone, like downloaded dependencies keyed on a lockfile hash: a miss only costs time, and an entry can be evicted at any moment. An artifact stores what a job produced, so another job, or a person, can use exactly that file. Deploy must ship the binary that was tested, and a cache miss there would be an outage, not a slowdown.

So `build` runs `actions/upload-artifact@v4` with a name like `app-binary`, and `deploy`, with `needs: build`, runs `actions/download-artifact@v4` with the same name. Since v4 an artifact is immutable and a name can be uploaded only once per run, so a matrix of builds needs a distinct name per job; hidden files are skipped unless I opt in. Downloading with no name fetches every artifact of the run.

Artifacts are kept for 90 days by default, adjustable per repository or with `retention-days` on the upload. For something small, like the version or an image tag, I skip artifacts and use a job output instead.

## Follow-ups
### A re-run of the deploy stage two weeks later fails with "artifact not found". Why?
Retention expired: it was set lower than 90 days in the repository settings or with `retention-days`. Keep release artifacts in a registry or release store, not only as workflow artifacts.

### Can a cache saved in one job be restored in another job of the same run?
Yes, if the key matches and the save finished first, but it is still a best-effort cache. Use it for dependencies, never for the output another job must have.

## Sources
- Asked in: https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html ; https://adhdecode.com/interviews/github-actions/reusable-workflows-composition/
- https://docs.github.com/en/actions/concepts/workflows-and-actions/workflow-artifacts
- https://docs.github.com/en/actions/tutorials/store-and-share-data
- https://github.com/actions/upload-artifact
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idoutputs
