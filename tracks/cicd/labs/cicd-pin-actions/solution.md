Five remote refs needed pinning: `actions/checkout@v4` in both workflows, `actions/upload-artifact@main` and `softprops/action-gh-release@v2.1.0` in `release.yml`, and `actions/setup-python@v5` inside the composite action. The action's steps run in the calling job, with its token, so a ref there is as dangerous as one in a workflow.

Each becomes `owner/repo@<sha> # <tag>`, for example `actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2`. A tag or a branch is a movable pointer: whoever controls the action's repo, or steals its credentials, can point it at new code. A commit SHA names exactly one tree of files. The comment keeps the version readable, and tools such as Dependabot update the SHA and the comment together.

`./.github/actions/setup-app` comes from your own commit, and `docker://python:3.12-slim` is an image, not an action repo (pin it by `@sha256:` digest in real repos), so neither belongs in `action-shas.txt`.

`retention_days` was a typo for `retention-days`. actionlint checks inputs only for popular actions at a major tag such as `@v4`; it missed this one at `@main` and would miss it again once pinned. GitHub would only have warned about an unexpected input, and the artifact kept the repository's default retention (90 days unless changed).
