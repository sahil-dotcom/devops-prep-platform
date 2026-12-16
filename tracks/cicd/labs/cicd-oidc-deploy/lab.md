# Deploy to AWS with OIDC behind an environment

`/lab` is the Example App's repo (`app/`), `example-org/example-app` on GitHub. Its workflow, `.github/workflows/deploy.yml`, tests the app and then syncs `app/` to S3 with the access keys of an IAM user, stored as the secrets `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`. Those keys never expire, work from any branch, and every job gets `permissions: write-all`. And `deploy` runs on pull requests too, whether or not the tests pass.

Switch to OIDC. The role `arn:aws:iam::123456789012:role/gha-deploy` already exists, with the trust policy in `trust-policy.json`, and the repo has a `production` environment.

- `deploy` gets credentials with `aws-actions/configure-aws-credentials`, from `role-to-assume` and `aws-region` (`eu-west-1`); no AWS keys are left
- only `deploy` may request an OIDC token, and it gets nothing else but `contents: read`
- `deploy` uses the `production` environment, runs after `test`, and only on `main`
- `trust-policy.json` lets only this repo's `production` environment assume the role

The trust policy matches the token's `sub` claim. This Lab assumes the name-based format, `repo:<owner>/<repo>:environment:<name>`. Repos created after July 15, 2026, and older ones that opt in to immutable subject claims, get a format with the owner's and repo's numeric IDs instead (`repo:<owner>@<id>/<repo>@<id>:...`); the check accepts that form too.

Nothing here runs on GitHub or calls AWS: the check reads your files. It passes when:

- actionlint reports no problems
- the workflow has no AWS access key, secret key or session token
- `deploy` gets `id-token: write` and `contents: read` and no other `write`, and no other job gets `id-token: write`
- `deploy` has `configure-aws-credentials` with `role-to-assume` set to the role above and an `aws-region`
- `deploy` uses `production`, needs `test`, and runs only on `main`
- the trust policy checks `aud` (`sts.amazonaws.com`) and the exact `sub` of the `production` environment, both under `StringEquals`

Run `actionlint` in the terminal to lint the workflow and `python3 -m json.tool trust-policy.json` to check the JSON, then press **Check**.
