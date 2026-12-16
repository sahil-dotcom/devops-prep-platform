# Least-privilege permissions

`/lab` is the Example App's repo (`app/`). Its CI workflow, `.github/workflows/ci.yml`, has three jobs:

- `test` checks out the code and runs the unit tests
- `comment` posts "Tests passed" on the pull request with `gh pr comment`
- `release` zips `app/` and uploads it to the release of a `v*` tag with `gh release upload`

A security review flagged `permissions: write-all`: every job's `GITHUB_TOKEN` can push code, approve its own changes and delete packages, so one compromised step can do all of that. Give each job only what it needs, and nothing by default.

Nothing here runs on GitHub: the check reads your workflow and works out the permissions each job ends up with. It passes when:

- actionlint reports no problems
- no `permissions: write-all` is left, at the top or on a job
- `test` gets `contents: read` and no `write`
- `comment` gets `pull-requests: write` and no other `write`
- `release` gets `contents: write` and no other `write`

Run `actionlint` in the terminal to lint the workflow, then press **Check**.
