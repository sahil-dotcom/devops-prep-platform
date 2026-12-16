# CI/CD Track research: GitHub Actions workflow syntax, Interview Questions, Lab ideas, grading

Date: 2026-12-13

**Status:** Part 1 done. Part 2 done (30 questions). Part 3 done (12 Labs, 3 reusable-workflow Labs). Part 4 done.

Scope: research input for a CI/CD Track (Beginner, Intermediate, Senior Levels) for senior DevOps interviews (5 to 10 years of experience), focused on writing GitHub Actions workflow YAML. Vocabulary follows `GLOSSARY.md` (Track, Level, Lab, Break-and-fix Lab, Learner, Interview Question, Key point, Model answer, Follow-up, Solution). Lab ideas follow the Docker Track format in `tracks/docker/labs/` (`lab.yaml` with `id`, `title`, `track`, `level`, `kind`, `exampleApp`, `editorFiles`, `hints`; `files/`; `setup.sh`; `check.sh` printing one JSON `Result` line per criterion with the `r()` helper; `solution.md` and a `solution/` overlay). Interview Questions follow `tracks/docker/interview/*.md` (frontmatter `id`, `track`, `level`, `title`; body with prompt, `## Key points`, `## Model answer`, `## Follow-ups`, `## Sources` with an "Asked in:" line).

How sources are cited: each fact ends with a source label in brackets (for example [ws-schedule]); the Sources section at the end maps every label to its URL, grouped by primary docs and by question-wording sources. Most links point to a specific docs.github.com page and anchor. Anchors on the workflow syntax page were read from the page HTML on 2026-12-13. `[unverified]` marks anything that could not be traced to a primary source. `[measured]` marks behaviour observed by running the tool locally on this host (actionlint 1.7.12, PyYAML 6.0.1, jsonschema 4.10.3) in the scratchpad.

---

## Part 1: Workflow syntax reference by Level

### Beginner

**Workflow file and jobs**
- Workflows live in `.github/workflows/*.yml`. Jobs run in parallel by default; `needs` makes them sequential [ws-jobs] [ws-needs].
- A job id must start with a letter or `_` and contain only alphanumerics, `-` or `_` [ws-jobid].
- `runs-on` picks the runner; it accepts a label, an array (all labels must match) or a `group`/`labels` mapping [ws-runs-on].
- Job `timeout-minutes` defaults to 360 [ws-job-timeout] [source note: read from a page summary, not an exact quote]. GitHub-hosted jobs are capped at 6 hours, self-hosted at 5 days [limits]. A workflow file must be 500 KB or smaller to trigger a run [limits].
- Default shell on Linux and macOS when none is set is `bash -e {0}`; an explicit `shell: bash` runs `bash --noprofile --norc -eo pipefail {0}` [ws-shell]. A single `run` may not exceed 21,000 characters [ws-run].

**Triggers and filters**
- `push` and `pull_request` accept `branches`/`branches-ignore`, `tags`/`tags-ignore`, `paths`/`paths-ignore`. You cannot use both `branches` and `branches-ignore` (or both `paths` and `paths-ignore`) for the same event [ws-branches] [ws-paths].
- With both a branch and a path filter, the workflow runs only when both are satisfied [ws-paths]. Path filters are not evaluated for pushes of tags [ws-paths].
- In `!` patterns order matters: a later negative pattern excludes, a later positive one re-includes [ws-paths].
- `pull_request` by default only runs for activity types `opened`, `synchronize` and `reopened`; use `types:` for others [ev-pull_request].
- `workflow_dispatch` inputs: types `boolean`, `choice`, `number`, `environment`, `string`; at most 25 top-level inputs; the workflow file must be on the default branch to get the trigger [ws-dispatch-inputs] [ev-workflow_dispatch].
- `schedule`: the shortest interval is once every 5 minutes; times are UTC unless `timezone` is set; runs use the latest commit on the default branch; runs can be delayed under high load; in public repositories scheduled workflows are disabled after 60 days without repository activity [ws-schedule] [ev-schedule].

```yaml
on:
  push:
    branches: [main, 'release/**']
    paths: ['src/**', '!src/**/*.md']
  pull_request:
    types: [opened, synchronize, reopened, labeled]
  workflow_dispatch:
    inputs:
      env:
        type: choice
        options: [staging, production]
  schedule:
    - cron: '17 3 * * 1'   # every Monday 03:17 UTC
```

**Steps, actions, env**
- A step either `uses:` an action or `run:`s a command. GitHub recommends including a version; a full commit SHA is the safest for stability and security [ws-steps-uses].
- `env` can be set at workflow, job and step level; the most specific wins, and a value in an `env` map cannot reference another key of the same map [ws-env].
- `secrets` scopes: organization, repository and environment [secrets-concept]. Names are alphanumeric or `_`, must not start with `GITHUB_` or a number; up to 1,000 organization, 100 repository and 100 environment secrets; each secret is limited to 48 KB; on a name clash the lowest level wins (environment over repository over organization) [secrets-ref].
- Secrets printed to logs are redacted, but "this redaction is not guaranteed" because values can be transformed [secrets-concept]. Do not put structured data (JSON, YAML) in one secret; mask derived values with `::add-mask::` [secure-use-secrets].

```yaml
jobs:
  test:
    runs-on: ubuntu-latest
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<40-hex-sha>   # v4
      - run: make test
        env:
          API_URL: ${{ vars.API_URL }}
          API_KEY: ${{ secrets.API_KEY }}
```

### Intermediate

**Matrix**
- A matrix generates at most 256 jobs per workflow run [ws-matrix] [limits].
- `include` entries are added to every original combination they do not overwrite; an entry that would overwrite an original value is added as a new combination [matrix-howto-include].
- `exclude` needs only a partial match, and all `include` combinations are processed after `exclude`, so `include` can add back an excluded combination [ws-matrix-exclude].
- `fail-fast` defaults to `true`: if any matrix job fails, GitHub cancels in-progress and queued jobs in that matrix. `continue-on-error: true` on a job keeps the other jobs running [ws-fail-fast]. `max-parallel` caps how many matrix jobs run at once [ws-max-parallel].
- A matrix can be built from a previous job's output with `fromJSON(needs.<job>.outputs.<name>)` [matrix-howto-output].
- `jobs.<job_id>.if` is evaluated before the matrix is applied [ws-job-if]. So `matrix` values cannot drive a job-level `if` [inference: the docs state only the evaluation order].

```yaml
strategy:
  fail-fast: false
  max-parallel: 4
  matrix:
    os: [ubuntu-latest, windows-latest]
    node: [20, 22]
    exclude:
      - os: windows-latest
        node: 20
    include:
      - os: ubuntu-latest
        node: 24
        experimental: true
continue-on-error: ${{ matrix.experimental == true }}
```

**Conditions, status functions, expressions**
- An `if` with no status function implicitly uses `success()` [expr-status].
- `success()`: all previous steps succeeded. `failure()`: any previous step failed, or for a job any ancestor job failed. `cancelled()`: the workflow was cancelled. `always()`: always true, even on cancel; GitHub advises `if: ${{ !cancelled() }}` instead for steps that should run on success or failure [expr-status].
- To add a condition to `failure()` you must still include `failure()`, or the implicit `success()` applies [expr-status].
- Falsy values: `false`, `0`, `-0`, `""`, `''`, `null` [expr-literals]. String literals inside `${{ }}` must use single quotes [expr-literals].
- Useful functions: `contains`, `startsWith`, `endsWith` (case-insensitive), `format`, `join`, `toJSON`, `fromJSON`, `hashFiles` (SHA-256 over matching files, empty string if none) [expr-functions].
- When a job in `needs` fails or is skipped, dependants are skipped unless their `if` uses a status function such as `always()` [ws-needs].

**Contexts and where they are available**
- Contexts: `github`, `env`, `vars`, `job`, `jobs` (reusable workflows only), `steps`, `runner`, `secrets`, `strategy`, `matrix`, `needs`, `inputs` [contexts].
- Availability is per key, for example: workflow `concurrency`: `github, inputs, vars`; `jobs.<id>.if`: `github, needs, vars, inputs`; `jobs.<id>.steps.if`: adds `strategy, matrix, job, runner, env, steps`; `jobs.<id>.with.<input>` (reusable call): `github, needs, strategy, matrix, inputs, vars`; `on.workflow_call.outputs.<id>.value`: `github, jobs, vars, inputs` [contexts-availability].
- So `secrets` cannot be used directly in an `if` and `env` cannot be used in a job-level `if` or in a reusable-workflow `with:` [contexts-availability]. actionlint reports the second case [measured].
- `steps.<id>.outcome` is the result before `continue-on-error`, `steps.<id>.conclusion` after it [contexts-steps].
- Step outputs are written to `$GITHUB_OUTPUT` and mapped to job outputs with `jobs.<id>.outputs`; a job output is at most 1 MB and all outputs of a run at most 50 MB [ws-job-outputs].

**Concurrency**
- At most one running and one pending run per concurrency group; a new pending run cancels the existing pending one. Group names are case-insensitive [concurrency-howto].
- `cancel-in-progress: true` also cancels the running one; it can be an expression [concurrency-howto].
- `queue: max` keeps up to 100 pending runs, and cannot be combined with `cancel-in-progress: true` (validation error) [ws-concurrency] [limits].
- Use `github.head_ref || github.run_id` as a fallback, because `head_ref` is only set for pull request events [concurrency-howto].

```yaml
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ !contains(github.ref, 'release/') }}
```

**Caching**
- `actions/cache` inputs: `key`, `path`, `restore-keys`, `enableCrossOsArchive`; output `cache-hit` is true only on an exact `key` match [caching-inputs]. Keys are at most 512 characters [caching-inputs].
- `restore-keys` are tried in order after an exact miss, each as a prefix match; when several caches match, the most recently created one wins [caching-matching].
- A run can restore caches from its own branch and the default branch; pull requests can also restore from the base branch. Caches from pull request runs are scoped to the merge ref. No access to sibling or child branches [caching-restrictions].
- 10 GB per repository by default; entries not accessed for over 7 days are evicted; at the limit the least recently accessed go first [caching-limits] [limits].
- `setup-node` (npm, Yarn, pnpm), `setup-python` (pip, pipenv, Poetry), `setup-java` (Gradle, Maven), `setup-go`, `setup-dotnet`, `setup-ruby` have built-in caching [caching-setup].
- New: job-level `cache-mode` (`read`, `write`, `write-only`, `none`) controls whether a job may restore or save caches [ws-cache-mode].

```yaml
- uses: actions/cache@<sha>   # v4
  with:
    path: ~/.npm
    key: npm-${{ runner.os }}-${{ hashFiles('**/package-lock.json') }}
    restore-keys: |
      npm-${{ runner.os }}-
```

**Artifacts**
- Artifacts persist job output after the job (binaries, logs, test reports) and pass files between jobs; caches are for reusing rarely changing dependencies [artifacts-concept].
- Default retention is 90 days; configurable 1 to 90 days for public repositories and 1 to 400 days for private ones [repo-actions-settings] [source note: read from a page summary, not an exact quote]. `retention-days` on upload must be 1 to 90 and cannot exceed the repository limit [upload-artifact] [artifacts-howto].
- v4 and later: artifacts are immutable; uploading to the same name from several jobs is not supported (use `overwrite: true` to replace, which creates a new artifact id); limit of 500 artifacts per job; hidden files are excluded by default; outputs `artifact-id`, `artifact-url`, `artifact-digest` [upload-artifact]. Current major in the README is v7 [upload-artifact].
- Downloading without a name downloads all artifacts of the run, one directory per artifact [artifacts-howto].

**Permissions and GITHUB_TOKEN**
- A fresh `GITHUB_TOKEN` is created at the start of each job and expires when the job finishes or after its maximum lifetime: 6 hours on GitHub-hosted runners, and on self-hosted runners it can be refreshed for up to 24 hours [github-token].
- Default for a new personal repository is the restricted setting: read only for `contents` and `packages`; organization repositories inherit the organization setting [repo-actions-settings].
- Setting any permission at workflow or job level sets every unspecified scope to `none`. Values: `read`, `write`, `none`; `id-token` accepts only `write` or `none`; shorthands `read-all`, `write-all`, `{}` [ws-permissions].
- Events created with `GITHUB_TOKEN` do not start new workflow runs. Exceptions: `workflow_dispatch` and `repository_dispatch` always create runs, and `pull_request` events with the `opened`, `synchronize` or `reopened` types create runs that wait for approval [github-token].
- Fork pull requests get a read-only `GITHUB_TOKEN` and no secrets (except `GITHUB_TOKEN`) [ev-pull_request].

```yaml
permissions:
  contents: read          # workflow default, everything else none
jobs:
  comment:
    permissions:
      contents: read
      pull-requests: write # only this job may comment
```

### Advanced (Senior)

**pull_request_target and workflow_run**
- `pull_request_target` runs in the context of the base repository's default branch, with secrets and a write token. GitHub warns that running untrusted code on it can lead to cache poisoning, unintended write access and secret exposure [ev-pull_request_target].
- These privileged triggers must not check out untrusted PR code; for privilege separation, `workflow_run` is the better trigger, and artifacts from other workflows must be treated as untrusted [secure-use-untrusted].
- `workflow_run` fires only if the workflow file is on the default branch, runs whatever the result (filter on `github.event.workflow_run.conclusion`), and cannot chain more than three levels [ev-workflow_run].
- Script injection: put untrusted values such as `github.event.pull_request.title` into an intermediate `env` variable, not inline in `run:` [secure-use-injection]. actionlint flags this [al-untrusted] [measured].

```yaml
on: pull_request_target
permissions:
  pull-requests: write
jobs:
  label:
    runs-on: ubuntu-latest
    steps:   # no checkout of the PR head here
      - run: gh pr edit "$PR" --add-label triage
        env:
          PR: ${{ github.event.pull_request.number }}
          GH_TOKEN: ${{ github.token }}
```

**Supply chain**
- Pinning to a full-length commit SHA is the way to use an action as an immutable release when no lockfile is used; tags can be moved or deleted [secure-use-third-party]. GitHub now also documents a workflow dependency lockfile that "supersedes SHA pinning for repositories that adopt it" [secure-use-third-party].
- Repository and organization policy "Require actions to be pinned to a full-length commit SHA" applies to all actions including GitHub-authored ones; reusable workflows can still be referenced by tag [repo-actions-settings].
- Dependabot can update actions, but does not create alerts for SHA-pinned actions [secure-use-dependabot]. Add `.github/workflows` to CODEOWNERS [secure-use-codeowners]. OpenSSF Scorecards flags unpinned actions and broad token permissions [secure-use-scorecards].

**Environments and approvals**
- `jobs.<id>.environment` takes a name or `{name, url}`; all deployment protection rules must pass before the job runs [ws-environment].
- Required reviewers: up to six users or teams, only one needs to approve, optional prevent self-review [environments-reviewers].
- Wait timer: an integer between 1 and 43,200 minutes (30 days) [environments-wait-timer]. Approvals can wait up to 30 days [limits].
- Deployment branches and tags: no restriction, protected branches only, or selected branches and tags by pattern [environments-branches].
- Deployment protection rules: at most 6 can be enabled on an environment at the same time; the docs do not say whether the built-in rules (required reviewers, wait timer) count toward the 6 [environments-custom-rules].
- Environment secrets are available only to jobs that reference the environment; if the environment requires approval, the job gets them only after a required reviewer approves [environments-secrets]. On Free, Pro and Team, reviewers, wait timers and custom rules are for public repositories only [environments-reviewers].

```yaml
deploy:
  needs: build
  runs-on: ubuntu-latest
  environment:
    name: production
    url: https://example.com
  steps:
    - run: ./deploy.sh
```

**OIDC to AWS**
- OIDC exchanges a short-lived token per job for cloud credentials, so no long-lived cloud secrets are stored in GitHub [oidc-concept].
- The job needs `permissions: id-token: write` (it does not grant write access to resources) and `contents: read` for checkout [oidc-aws].
- AWS IAM identity provider: `https://token.actions.githubusercontent.com`, audience `sts.amazonaws.com` [oidc-aws].
- Trust policy must condition on `token.actions.githubusercontent.com:sub` (for example `repo:octo-org/octo-repo:ref:refs/heads/main`, or `repo:ORG/REPO:environment:NAME`) and `:aud`; GitHub says you must define at least one condition so untrusted repositories cannot get tokens [oidc-aws]. Repositories created after July 15, 2026, and older repositories that opt in to immutable subject claims, use an immutable `sub` format with owner and repository ids [oidc-aws] [oidc-concept].
- Token claims include `job_workflow_ref` (the reusable workflow that ran), `environment`, `ref`, `repository` [oidc-concept].

```yaml
permissions:
  id-token: write
  contents: read
jobs:
  deploy:
    runs-on: ubuntu-latest
    environment: production
    steps:
      - uses: aws-actions/configure-aws-credentials@<sha>
        with:
          role-to-assume: arn:aws:iam::123456789012:role/gha-deploy
          aws-region: eu-west-1
```

```json
"Condition": {
  "StringEquals": {
    "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
    "token.actions.githubusercontent.com:sub": "repo:octo-org/octo-repo:environment:production"
  }
}
```

**Composite actions**
- `action.yml` (preferred) or `action.yaml`; required keys `name`, `description`, `runs` [metadata].
- `runs.using: composite` with `runs.steps` that are `run` or `uses` steps; `shell` is required on every `run` step [metadata-composite].
- Inputs are read with the `inputs` context; `required: true` does not error automatically if the input is missing; composite outputs need `value` (for example `${{ steps.x.outputs.y }}`) [metadata-inputs] [metadata-outputs].

```yaml
# .github/actions/setup-app/action.yml
name: Setup app
description: Install Node and dependencies
inputs:
  node-version: { required: false, default: '22' }
outputs:
  cache-hit: { description: npm cache hit, value: '${{ steps.node.outputs.cache-hit }}' }
runs:
  using: composite
  steps:
    - id: node
      uses: actions/setup-node@<sha>
      with: { node-version: '${{ inputs.node-version }}', cache: npm }
    - run: npm ci
      shell: bash
```

**Reusable workflows**
- Callee declares `on.workflow_call` with `inputs` (types `boolean`, `number`, `string`; `type` required), `secrets` (with `required`) and `outputs` whose `value` maps to `jobs.<id>.outputs.<name>` [ws-workflow_call] [ws-workflow_call-outputs]. Passing an input or secret the callee does not declare is an error [ws-workflow_call].
- Caller uses `uses:` at job level, not in a step: `./.github/workflows/x.yml` (same commit), `{owner}/{repo}/.github/workflows/x.yml@{ref}` (SHA, tag or branch), or `$/.github/workflows/x.yml`, which GitHub calls the recommended syntax for a workflow in the same repository (no `@ref`, not on GHES). No expressions in `uses` [ws-job-uses] [reuse-howto-call].
- A calling job may only use `name`, `uses`, `with`, `secrets` (including `secrets: inherit`), `strategy`, `needs`, `if`, `concurrency`, `permissions`, `cache-mode` [reusable-ref-keywords]. It cannot use `environment` or `runs-on` [reuse-howto-inputs] [al-reusable] [measured].
- `secrets: inherit` passes all secrets the caller can see (organization, repository, environment), within one organization or across organizations of one enterprise [ws-secrets-inherit]. Secrets reach only the directly called workflow: in A to B to C, C gets A's secret only if B passes it on [reuse-howto-nested-secrets].
- Outputs: map step outputs to callee job outputs, then to `on.workflow_call.outputs`; the caller reads `needs.<calling-job>.outputs.<name>` [reuse-howto-outputs].
- Limits: up to ten levels of workflows (caller plus nine) and a maximum of 50 unique reusable workflows from one workflow file, nested trees included; no loops [reusable-ref-limits] [reuse-howto-nesting]. (Older docs said four levels and 20 workflows; the current docs say ten and 50.)
- Not inherited: the caller's workflow-level `env` is not passed to the callee, and the callee's `env` is not visible to the caller; use `vars` or outputs [reusable-ref-limits].
- `github` context in the callee is the caller's; the callee gets `github.token`. `GITHUB_TOKEN` permissions can only stay the same or be reduced down the chain; with no `permissions` on the calling job the callee gets the default token permissions [reusable-ref-permissions] [reuse-howto-nesting].
- A matrix job can call a reusable workflow, one call per combination [reuse-howto-matrix].
- Org standardisation: organization or enterprise rulesets can "Require workflows to pass before merging"; ruleset workflows ignore `branches`/`paths`/`types` filters, must listen on `pull_request`, `pull_request_target` or `merge_group`, and visibility must match the target repositories [rulesets-require-workflows].

```yaml
# .github/workflows/build.yml (callee)
on:
  workflow_call:
    inputs:
      node-version: { type: string, required: true }
    secrets:
      npm-token: { required: true }
    outputs:
      image-tag:
        value: ${{ jobs.build.outputs.tag }}
jobs:
  build:
    runs-on: ubuntu-latest
    outputs:
      tag: ${{ steps.t.outputs.tag }}
    steps:
      - id: t
        run: echo "tag=${GITHUB_SHA::12}" >> "$GITHUB_OUTPUT"
```

```yaml
# .github/workflows/ci.yml (caller)
on: push
permissions: { contents: read }
jobs:
  build:
    uses: ./.github/workflows/build.yml
    with: { node-version: '22' }
    secrets: { npm-token: '${{ secrets.NPM_TOKEN }}' }
  deploy:
    needs: build
    runs-on: ubuntu-latest
    steps:
      - run: echo "deploying ${{ needs.build.outputs.image-tag }}"
```

**Required checks with skipped work (monorepos)**
- A workflow skipped by path or branch filtering or a commit message leaves its required checks "Pending" and blocks merging; GitHub's advice is to avoid requiring workflows that can be skipped. A job skipped by a conditional reports "Success" [required-checks-skipped]. This is why monorepos run the workflow always and skip jobs with `if:` on a change-detection job's output.

---

## Part 2: Interview Questions

30 scenario questions: 8 Beginner, 11 Intermediate, 11 Senior. Each one lists where the wording (or close wording) was asked on a public page fetched on 2026-12-13, the Key points with their primary source, and one Follow-up with a short answer. To turn one into a Track file, use the Docker format: frontmatter `id`, `track: cicd`, `level`, `title`; the prompt; `## Key points`; `## Model answer` (to be written); `## Follow-ups`; `## Sources` with the "Asked in:" line.

No public interview page was found that names `pull_request_target` or "pwn request" in a question (searched 2026-12-13); S4 adapts the closest fork-security wording and says so.

### Beginner

#### B1. Walk me through the CI a pull request goes through before it can merge
- **Level:** beginner
- **Asked in:** [q-bregman] ("Can you describe an example of a CI (and/or CD) process starting the moment a developer submitted a change/PR to a repository?"; also "You need to run unit tests every time a change submitted to a given project. Describe in details how your pipeline would look like")
- **Key points:**
  - `on: pull_request` runs by default for `opened`, `synchronize` and `reopened` [ev-pull_request].
  - For an open, mergeable PR the run tests the merge commit: `GITHUB_REF` is `refs/pull/<n>/merge` [ev-pull_request].
  - Jobs (lint, unit test, build) run in parallel by default; `needs` orders the ones that depend on others [ws-jobs] [ws-needs].
  - Branch protection or a ruleset with "Require status checks to pass before merging" blocks the merge until the checks pass [rulesets-status-checks].
  - PRs from forks get a read-only `GITHUB_TOKEN` and no secrets [ev-pull_request].
  - Set `timeout-minutes` per job; the default is 360 [ws-job-timeout] [source note: read from a page summary, not an exact quote].
- **Follow-up:** Why test the merge commit and not just the branch head? *It shows whether the change still works on top of the current base branch, which is what will actually land [ev-pull_request].*

#### B2. Deploy must only run after tests pass, and the team must hear about failures
- **Level:** beginner
- **Asked in:** [q-bregman] ("True or False? In Github Actions, jobs are executed in parallel by default"; "How to create dependencies between jobs so one job runs after another?"; "Whenever a build fails, you would like to notify the team owning the job")
- **Key points:**
  - Jobs run in parallel unless `needs` is set [ws-jobs] [ws-needs].
  - If a job in `needs` fails or is skipped, dependants are skipped unless their `if` uses a status function [ws-needs].
  - An `if` with no status function implies `success()` [expr-status].
  - A notify job uses `needs: [test, deploy]` and `if: failure()`; for jobs, `failure()` is true if any ancestor failed [expr-status].
  - Data passes between jobs through `jobs.<id>.outputs` and `needs.<id>.outputs` (1 MB per job) [ws-job-outputs].
- **Follow-up:** Why does `if: github.ref == 'refs/heads/main'` on the notify job stop it running after a failure? *Without a status function, `success()` is added implicitly; write `if: failure() && github.ref == 'refs/heads/main'` [expr-status].*

#### B3. The workflow runs on every push. Make it run only for the backend on main and release branches
- **Level:** beginner
- **Asked in:** [q-yorke] ("How can workflow triggers be configured to run only when specific file paths are modified, or to ignore changes in certain paths?")
- **Key points:**
  - Use `branches` and `paths` under `push`/`pull_request`; you cannot combine `branches` with `branches-ignore`, or `paths` with `paths-ignore`, for one event [ws-branches] [ws-paths].
  - With both filters, the workflow runs only if both match [ws-paths].
  - Negative `!` patterns are order-sensitive [ws-paths].
  - Path filters are not evaluated for tag pushes [ws-paths].
  - For other PR activity (for example `labeled`) add `types:` [ev-pull_request].
- **Follow-up:** A required check from this workflow now sits on "Pending" for docs-only PRs. Why? *A workflow skipped by path filtering leaves its required checks pending [required-checks-skipped]. See I6.*

#### B4. The same secret name exists at org, repo and environment level. Which one does a job get?
- **Level:** beginner
- **Asked in:** [q-yorke] ("Can secrets defined at different levels (repository, environment, organization) have the same name, and how are they prioritized?")
- **Key points:**
  - Secrets can live at organization, repository and environment level [secrets-concept].
  - The lowest level wins: environment over repository over organization [secrets-ref].
  - Limits: 1,000 org, 100 repo, 100 environment secrets; 48 KB each [secrets-ref].
  - Environment secrets reach only jobs that reference the environment; if the environment requires approval, the job gets them only after a required reviewer approves [environments-secrets].
  - Log redaction is automatic but "not guaranteed" [secrets-concept].
  - Fork PR runs get no secrets except `GITHUB_TOKEN` [ev-pull_request].
- **Follow-up:** Why not store all credentials as one JSON secret? *Redaction relies on exact matches, so parts of a structured value can leak; use one secret per value [secure-use-secrets].*

#### B5. Run the tests on three Node versions and two operating systems
- **Level:** beginner
- **Asked in:** [q-yorke] ("How can Actions run tests against multiple language versions (e.g., Python 3.9, 3.10, 3.11) using a matrix?")
- **Key points:**
  - `strategy.matrix` creates one job per combination, at most 256 per run [ws-matrix] [limits].
  - `exclude` matches partially; `include` is processed after `exclude` and can add new combinations or extra keys [ws-matrix-exclude] [matrix-howto-include].
  - `fail-fast` defaults to `true` and cancels the rest of the matrix on the first failure [ws-fail-fast].
  - `max-parallel` caps simultaneous matrix jobs [ws-max-parallel].
  - `continue-on-error: ${{ matrix.experimental }}` lets one combination fail without failing the run [matrix-howto-include] [ws-fail-fast].
- **Follow-up:** You added `include: [{node: 24}]` and got one extra job, not six. Why? *An include entry that cannot be added to an original combination without overwriting a value becomes a new combination of its own [matrix-howto-include].*

#### B6. The build job makes a binary; the deploy job needs it. Cache or artifact?
- **Level:** beginner
- **Asked in:** [q-yorke] ("How can a cache created in one job be restored in a different job within the same workflow run?")
- **Key points:**
  - Artifacts are for job output (binaries, logs, reports) and passing files between jobs; caches are for dependencies that rarely change [artifacts-concept].
  - Default retention is 90 days; 1 to 90 days for public and 1 to 400 for private repositories [repo-actions-settings] [source note: read from a page summary, not an exact quote].
  - From v4, artifacts are immutable and one name cannot be uploaded from several jobs; hidden files are skipped by default [upload-artifact].
  - Downloading with no name fetches every artifact of the run [artifacts-howto].
  - Small values (a version, an image tag) go through job outputs instead [ws-job-outputs].
- **Follow-up:** A re-run of the deploy stage two weeks later fails with "artifact not found". Why? *Retention expired (set lower than 90 days in the repo or `retention-days`); keep release artifacts in a registry instead [repo-actions-settings] [upload-artifact]. (Close to [q-adhd-reusable] "artifact expiry" scenario.)*

#### B7. How do you lock down what a workflow's token can do?
- **Level:** beginner
- **Asked in:** [q-datacamp] ("15. How do you secure a CI/CD pipeline?")
- **Key points:**
  - A fresh `GITHUB_TOKEN` is created per job and expires when the job ends [github-token].
  - New personal repositories default to the restricted setting (read for `contents` and `packages`); org repos inherit the org setting [repo-actions-settings].
  - Setting any permission sets all unspecified ones to `none`; set `contents: read` at the top and grant `write` per job [ws-permissions] [secure-use-third-party].
  - `id-token` accepts only `write` or `none` [ws-permissions].
  - Fork PRs get a read-only token [ev-pull_request].
- **Follow-up:** A workflow pushes a tag with `GITHUB_TOKEN`, but the release workflow on `push: tags` never starts. Why? *Events created by `GITHUB_TOKEN` do not create new runs. Exceptions: `workflow_dispatch` and `repository_dispatch` always create runs, and `pull_request` events with the `opened`, `synchronize` or `reopened` types create runs that wait for approval [github-token].*

#### B8. Continuous delivery or continuous deployment: how would you gate production in GitHub Actions?
- **Level:** beginner
- **Asked in:** [q-bregman] ("What is difference between Continuous Delivery and Continuous Deployment?")
- **Key points:**
  - Continuous delivery keeps a human release decision; continuous deployment ships every passing change automatically [unverified: definition from interview pages, not a primary source].
  - A job with `environment: production` waits for all protection rules [ws-environment].
  - Required reviewers: up to six users or teams, one approval is enough, optional "prevent self-review" [environments-reviewers].
  - Wait timer: 1 to 43,200 minutes; approvals can wait up to 30 days [environments-wait-timer] [limits].
  - Deployment branches and tags restrict which refs can deploy [environments-branches].
- **Follow-up:** On a private repo on the Team plan the reviewers option is missing. Why? *On Free, Pro and Team, required reviewers and wait timers are available only for public repositories [environments-reviewers].*

### Intermediate

#### I1. CI takes 45 minutes and fails often. Make it fast and reliable
- **Level:** intermediate
- **Asked in:** [q-handbook-ci] ("Your CI/CD pipeline is taking too long (45+ minutes) and failing frequently."); [q-adhd-debug] ("Your workflow is slow: it takes 1 hour to build and deploy.")
- **Key points:**
  - Cache dependencies with a key from `hashFiles` of the lockfile and prefix `restore-keys`, or the built-in cache of `setup-node`/`setup-python`/`setup-java` [caching-matching] [caching-setup].
  - Cache budget: 10 GB per repo, eviction after 7 days without access [caching-limits].
  - Split independent work into parallel jobs and matrix shards; jobs run in parallel unless `needs` says otherwise [ws-jobs] [ws-matrix].
  - Cancel superseded runs with `concurrency` and `cancel-in-progress` [concurrency-howto].
  - Set realistic `timeout-minutes` so hung jobs fail early instead of after 360 minutes [ws-job-timeout].
  - Parallelism is capped by plan: 20 concurrent jobs on Free, 40 Pro, 60 Team, 500 Enterprise (standard runners) [limits].
- **Follow-up:** How do you handle cache invalidation? *The key changes when the lockfile hash changes; `restore-keys` give a partial warm start, and `cache-hit` is true only on an exact key match, so the install step must still run on a partial hit [caching-inputs] [caching-matching].*

#### I2. A test fails one run in ten. What do you do in the pipeline?
- **Level:** intermediate
- **Asked in:** [q-handbook-ci] ("What's your strategy for flaky tests?"); [q-adhd-debug] ("You have a workflow that sometimes succeeds and sometimes fails based on random conditions")
- **Key points:**
  - Re-run failed jobs (or one job) within 30 days, at most 50 re-runs per run; dependants re-run too [rerun] [limits].
  - Re-run with "Enable debug logging" (`gh run rerun --debug`) for runner diagnostic and step debug logs [rerun].
  - Re-runs use the original `GITHUB_SHA`, `GITHUB_REF` and the original actor's privileges [rerun].
  - Quarantine known-flaky tests in a separate job with `continue-on-error: true`, so they report without blocking [ws-fail-fast].
  - Always upload test reports with `if: ${{ !cancelled() }}` so failures are inspectable [expr-status] [artifacts-concept].
  - Track flake rate and fix root causes (shared state, time, network) rather than retrying forever [unverified].
- **Follow-up:** A step has `continue-on-error: true`. How do you still detect that it failed? *`steps.<id>.outcome` is `failure` while `steps.<id>.conclusion` is `success` [contexts-steps].*

#### I3. Some jobs on a branch get cache hits and others say "cache not found"
- **Level:** intermediate
- **Asked in:** [q-adhd-caching] ("a job reports \"cache not found\" even though other jobs in the same branch are using the same dependencies."); [q-yorke] ("What is the scope of a cache? Is it shared across PRs?")
- **Key points:**
  - A run restores caches from its own branch and the default branch; PRs also from the base branch; never from sibling or child branches [caching-restrictions].
  - Caches written by PR runs are scoped to `refs/pull/<n>/merge` and only that PR can restore them [caching-restrictions].
  - Keys differ if they include `runner.os`, matrix values or a different lockfile [caching-matching] [unverified: typical cause, not stated in docs].
  - Entries unused for 7 days are evicted, and the least recently used go first at the 10 GB limit [caching-limits].
  - Restore keys match by prefix, most recent first [caching-matching].
  - Keys longer than 512 characters fail [caching-inputs].
- **Follow-up:** How do you warm caches for PRs? *Save them from a `push` to the default branch, because every branch can read the default branch's caches [caching-restrictions].*

#### I4. Five pushes to a PR start five runs, and two staging deploys collided
- **Level:** intermediate
- **Asked in:** [q-adhd-concurrency] ("Two engineers push commits within 1 second of each other."; "Only the latest commit should deploy; the others are wasted.")
- **Key points:**
  - A concurrency group allows one running and one pending run; a newer pending run replaces the older pending one [concurrency-howto].
  - `cancel-in-progress: true` also cancels the running one; group on `${{ github.workflow }}-${{ github.ref }}` for CI [concurrency-howto].
  - `github.head_ref` exists only for PR events; fall back to `github.run_id` [concurrency-howto].
  - Group names are case-insensitive [concurrency-howto].
  - Workflow-level `concurrency` may only use `github`, `inputs`, `vars`; job-level also `needs`, `strategy`, `matrix` [contexts-availability].
  - `queue: max` holds up to 100 pending runs and cannot be combined with `cancel-in-progress: true` [ws-concurrency] [limits].
- **Follow-up:** `cancel-in-progress` killed a production deploy halfway. How do you avoid that? *Use a job-level group for the deploy job without `cancel-in-progress` (or with `queue: max`), and keep cancellation on the build jobs only [ws-concurrency] [concurrency-howto]. (From [q-adhd-concurrency] "the old build had already deployed to production".)*

#### I5. Monorepo with 20 services: build and test only what changed
- **Level:** intermediate
- **Asked in:** [q-adhd-monorepo] ("You want to run CI only for services that changed."); [q-adhd-matrix] ("You want to run tests for only the services that changed in a PR.")
- **Key points:**
  - `on.<event>.paths` gates the whole workflow, not single jobs [ws-paths].
  - A change-detection job (for example `dorny/paths-filter`) exposes outputs per filter, and later jobs use `if: needs.changes.outputs.api == 'true'` [dorny].
  - `dorny/paths-filter` compares against the PR base for PR events and needs a checkout for push events [dorny].
  - A JSON list output becomes a dynamic matrix with `fromJSON` [matrix-howto-output].
  - Shared code (libraries, lockfiles, the workflow file itself) must be in every dependent filter [unverified: design practice; [q-adhd-monorepo] question 2 and 5 describe the failure].
  - `dorny/paths-filter` filename outputs can be attacker-influenced on PRs, so never interpolate them into `run:` [dorny] [secure-use-injection].
- **Follow-up:** How do you keep a required check meaningful when the job is skipped? *See I6: skipped jobs report Success, skipped workflows stay Pending [required-checks-skipped].*

#### I6. Path filters made a required check hang on "Pending" and PRs cannot merge
- **Level:** intermediate
- **Asked in:** [q-gh-44490] ("Allow required checks to pass/skip, not fail, when using path filtering")
- **Key points:**
  - A workflow skipped by path or branch filters leaves its required checks Pending; GitHub advises not to require workflows that can be skipped [required-checks-skipped].
  - A job skipped by its `if:` reports Success [required-checks-skipped].
  - Pattern: run the workflow always, detect changes in a first job, skip jobs with `if:`, and require a single final gate job [required-checks-skipped] [dorny].
  - The gate needs `if: always()` (or `!cancelled()`) and must fail when any `needs.<job>.result` is `failure` or `cancelled`; values are `success`, `failure`, `cancelled`, `skipped` [expr-status] [contexts-needs].
  - Merge queues need the `merge_group` trigger, or required checks never report [required-checks-skipped].
- **Follow-up:** Why must the gate not just be `needs: [a, b]` without `if: always()`? *If a dependency fails the gate is skipped, and a skipped job reports Success, so a failing PR could merge [ws-needs] [required-checks-skipped].*

#### I7. Composite action or reusable workflow: which one for a shared "setup and test" sequence?
- **Level:** intermediate
- **Asked in:** [q-yorke] ("What is the difference between a composite action and a reusable workflow? When should I use each?")
- **Key points:**
  - A composite action is `runs.using: composite` with steps; every `run` step needs `shell`; inputs come from the `inputs` context [metadata-composite] [metadata-inputs].
  - A composite runs as one step inside the caller's job, on the caller's runner [metadata-composite].
  - A reusable workflow is called with `uses:` at job level and brings its own jobs and `runs-on` [reuse-howto-call] [reusable-ref-keywords].
  - Secrets must be passed explicitly or with `secrets: inherit` [ws-secrets-inherit].
  - The caller's workflow-level `env` does not reach the callee [reusable-ref-limits].
  - Limits: ten levels, 50 unique reusable workflows per workflow file [reusable-ref-limits].
- **Follow-up:** Does `GITHUB_TOKEN` in a called workflow get the caller's permissions or the callee repo's? *The caller's: the `github` context belongs to the caller, and permissions can only be kept or reduced down the chain [reusable-ref-permissions]. (Asked in [q-yorke].)*

#### I8. A workflow change printed a production API key into public Actions logs
- **Level:** intermediate
- **Asked in:** [q-adhd-secrets] ("Your team has production API keys stored in GitHub Secrets." followed by logging env vars); [q-adhd-security] ("The secret is now visible in the public repo's Actions logs forever.")
- **Key points:**
  - Rotate the secret and delete the log; GitHub says to do both when a secret appears unredacted [secure-use-secrets].
  - Redaction is not guaranteed because values can be transformed (base64, URL encoding, JSON) [secrets-concept].
  - Register derived values with `::add-mask::`; do not store structured data as one secret [secure-use-secrets].
  - The runner can only redact secrets used in the current job [secrets-concept].
  - Prevent recurrence: CODEOWNERS on `.github/workflows`, environment reviewers for production secrets, least-privilege tokens [secure-use-codeowners] [environments-secrets].
- **Follow-up:** Why did a base64 copy of the secret show in clear text? *Redaction matches the exact value; derived values must be masked separately [secure-use-secrets].*

#### I9. 80 workflows share one IAM user's access keys. Replace them
- **Level:** intermediate
- **Asked in:** [q-adhd-oidc] ("Your team stores AWS credentials in GitHub Secrets to deploy applications.")
- **Key points:**
  - OIDC gives a short-lived token per job, so no long-lived cloud keys live in GitHub [oidc-concept].
  - The job needs `permissions: id-token: write` (plus `contents: read` for checkout) [oidc-aws].
  - IAM provider `https://token.actions.githubusercontent.com`, audience `sts.amazonaws.com` [oidc-aws].
  - The role trust policy must condition on `:sub` (for example `repo:org/repo:environment:production`) and `:aud`; at least one condition is mandatory [oidc-aws].
  - `aws-actions/configure-aws-credentials` with `role-to-assume` and `aws-region` [oidc-aws].
  - Rotate and delete the old keys after cut-over [secure-use-secrets].
- **Follow-up:** The trust policy says `repo:org/*`. What is wrong? *Any repository and branch in the org can assume the role; pin `sub` to the repo and to an environment or branch [oidc-aws].*

#### I10. The prod job was approved, but it cannot see an environment secret the UI shows as configured
- **Level:** intermediate
- **Asked in:** [q-adhd-secrets] ("The secret shows as configured, but the job can't access it.")
- **Key points:**
  - Environment secrets go only to jobs that reference that environment [environments-secrets].
  - A job that calls a reusable workflow cannot use `environment`; it must be set on the job inside the callee [reuse-howto-inputs].
  - With `secrets:` declared explicitly in the callee, only declared secrets are passed; `secrets: inherit` passes org, repo and environment secrets [ws-secrets-inherit].
  - Deployment branch rules can block the ref even when the secret exists [environments-branches].
  - Secrets cannot be read in `if:` (not in `jobs.<id>.if` or `steps.if` availability) [contexts-availability].
- **Follow-up:** How do you require two different people to approve production? *Required reviewers need only one approval [environments-reviewers]; a second gate needs a deployment protection rule from a GitHub App (at most 6 protection rules can be enabled on an environment at the same time; the docs do not say whether required reviewers and the wait timer count toward the 6) [environments-custom-rules] or a second environment [unverified: pattern].*

#### I11. Add a nightly security scan and a manual "deploy this tag" button
- **Level:** intermediate
- **Asked in:** [q-yorke] ("Can scheduled workflows (`on: schedule`) bypass branch protection rules that require approvals?")
- **Key points:**
  - `schedule` minimum interval is 5 minutes, UTC unless `timezone` is set, and runs the latest commit on the default branch [ws-schedule] [ev-schedule].
  - Scheduled runs can be delayed under load and are disabled after 60 days of inactivity in public repos [ev-schedule].
  - `workflow_dispatch` needs the file on the default branch; up to 25 inputs of type `boolean`, `choice`, `number`, `environment`, `string` [ev-workflow_dispatch] [ws-dispatch-inputs].
  - A scheduled or dispatched deploy job still waits for the environment's protection rules [ws-environment].
  - Concurrency on the deploy prevents a dispatch racing the nightly job [concurrency-howto].
- **Follow-up:** The cron fired 20 minutes late. Bug? *No: scheduled events can be delayed during high load; avoid the top of the hour [ev-schedule] [unverified: "avoid top of hour" advice].*

### Senior

#### S1. 50 services have near-identical workflows and a security fix took 8 hours. Standardise them
- **Level:** senior
- **Asked in:** [q-adhd-reusable] ("How do you prevent this from happening again?" after a fix across 50 near-identical workflows); [q-adhd-monorepo] ("creating and maintaining 100 individual workflow files (one per service) is cumbersome.")
- **Key points:**
  - Central reusable workflows called as `{owner}/{repo}/.github/workflows/x.yml@{ref}`, ref being a SHA, tag or branch [ws-job-uses].
  - Private callee repos must allow access; a public caller can only use public reusable workflows [reusable-ref-limits].
  - Typed `inputs`, declared `secrets` (or `secrets: inherit` within one org or enterprise) and `outputs` form the contract [ws-workflow_call] [ws-secrets-inherit].
  - Limits: ten levels and 50 unique reusable workflows per workflow file [reusable-ref-limits].
  - Org rulesets can "Require workflows to pass before merging" so a central workflow runs on every repo [rulesets-require-workflows].
  - The SHA-pinning policy still lets reusable workflows be referenced by tag [repo-actions-settings].
- **Follow-up:** How do teams opt in to new versions gradually? *Callers pin a major tag or SHA; publish new versions under new tags and let Dependabot raise update PRs [secure-use-dependabot] [unverified: Dependabot support for reusable workflow refs not checked]. (Follow-up asked in [q-adhd-reusable].)*

#### S2. A renamed input in the shared workflow broke all 50 callers for an hour
- **Level:** senior
- **Asked in:** [q-adhd-reusable] (renamed input broke all services; "Design a testing strategy that verifies a new reusable workflow version doesn't break existing callers.")
- **Key points:**
  - Passing an input the callee does not declare is an error; a missing required input fails the call [ws-workflow_call] [reuse-howto-inputs].
  - Caller value types must match the declared type [reuse-howto-inputs].
  - Callers pinned to a SHA or release tag are not hit by a change on `main` [ws-job-uses].
  - actionlint reports missing, undefined and mistyped inputs and secrets, but only for local `./` callees [al-reusable-all].
  - Treat inputs as an API: add new optional inputs, deprecate old ones, and break only with a new major tag [unverified: practice].
  - Test the callee in its own repo with sample callers (actionlint, and act for local callees) before tagging [al-reusable-all] [act-reusable-src].
- **Follow-up:** Why can actionlint not catch this for remote callers? *Its caller-side input and secret checks only work with local reusable workflows starting with `./` [al-reusable-all].*

#### S3. Security wants a scan that every repo must pass and teams cannot remove
- **Level:** senior
- **Asked in:** [q-adhd-security] ("How do you scale security policies across a monorepo?" across 50 services)
- **Key points:**
  - Org or enterprise rulesets: "Require workflows to pass before merging" with a source repo and workflow [rulesets-require-workflows].
  - The required workflow must listen on `pull_request`, `pull_request_target` or `merge_group`; `branches`, `paths`, `types` filters are ignored [rulesets-require-workflows].
  - Workflow visibility must match the target repos (public, internal, private) [rulesets-require-workflows].
  - The rule itself blocks direct pushes, because ruleset workflows run only as part of pull requests and the merge queue; so do not apply it to a ruleset that targets all branches [rulesets-require-workflows].
  - Protect workflow files with CODEOWNERS and run OpenSSF Scorecards [secure-use-codeowners] [secure-use-scorecards].
- **Follow-up:** Why do some repos never report the required check in the merge queue? *The workflow lacks `merge_group` [rulesets-require-workflows] [required-checks-skipped].*

#### S4. Fork contributors' PRs need an automatic label and comment, which need a write token. Design it safely
- **Level:** senior
- **Asked in:** close wording only: [q-yorke] ("What is the best practice for managing sensitive credentials needed by a workflow in a _public_ repository?"; "What are the security best practices when using self-hosted runners, especially with public repositories or PRs from forks?"). No interview page naming `pull_request_target` was found.
- **Key points:**
  - `pull_request_target` runs in the base repo's default-branch context with secrets and the base repo's token [ev-pull_request_target] [pr-target].
  - Checking out and executing PR code under it is a "pwn request"; checked-out code may only be inspected as data [pr-target] [securitylab-pwn].
  - Build commands like `npm install` run attacker code too, and `persist-credentials` defaults to true, leaving the token on disk [securitylab-pwn].
  - Split: untrusted `pull_request` builds and uploads results; privileged `workflow_run` consumes them and treats artifacts as untrusted [securitylab-pwn] [secure-use-untrusted].
  - Label gating ("safe to test") is racy and only a stopgap [securitylab-pwn].
  - `pull_request_target` gets read-only cache access, and GitHub is adding a default policy blocking it in public repos (enforcement from 2026-12-02) [pr-target].
- **Follow-up:** You fixed the workflow on `main`. Is the hole closed? *Not for PRs opened before the fix if they still run the old workflow version; close or rebase them [securitylab-pwn].*

#### S5. A third-party action you use was compromised and its tags now point at malicious code
- **Level:** senior
- **Asked in:** [q-adhd-security] ("The action's repository is compromised.")
- **Key points:**
  - Tags can be moved or deleted by anyone who gains access to the action repo [secure-use-third-party].
  - Pin every action to a full-length commit SHA, verified to come from the action's repo, not a fork [secure-use-third-party].
  - GitHub now documents workflow dependency lockfiles, which supersede SHA pinning where adopted [secure-use-third-party].
  - Enforce with the "Require actions to be pinned to a full-length commit SHA" policy [repo-actions-settings].
  - Dependabot updates actions, but does not raise alerts for SHA-pinned actions [secure-use-dependabot].
  - Minimal `permissions` per job and short-lived OIDC credentials limit blast radius [ws-permissions] [oidc-concept].
- **Follow-up:** With SHA pins, how do you still get security fixes? *Dependabot version updates open PRs that move the SHA; review them [secure-use-dependabot].*

#### S6. Any workflow in the repo can assume any cloud role, and a frontend change reached the prod database
- **Level:** senior
- **Asked in:** [q-adhd-oidc] ("ANY workflow in the repo can assume ANY role in all three clouds."; "Someone modified the workflow to assume a different AWS role than intended.")
- **Key points:**
  - Condition each role's trust policy on `sub` (repo plus environment or branch) and `aud`; at least one condition is required [oidc-aws].
  - Use environment-based subjects (`repo:ORG/REPO:environment:prod`) so only jobs that passed the environment's rules can assume the prod role [oidc-aws] [environments-reviewers].
  - The token's `job_workflow_ref` claim names the reusable workflow that ran [oidc-concept], but "Support for custom claims for OIDC is unavailable in AWS" [oidc-aws], so restricting an AWS role to one central deploy workflow through the trust policy is [unverified]; use the environment subject instead.
  - New repos (after 2026-07-15) use an immutable `sub` with owner and repo ids; trust policies must match the format [oidc-aws].
  - Grant `id-token: write` only on deploy jobs [ws-permissions].
- **Follow-up:** How do you prove which teams deployed to prod last month? *CloudTrail `AssumeRoleWithWebIdentity` events per role, joined with environment deployment history [unverified].*

#### S7. Design a blue-green release driven from GitHub Actions, including rollback
- **Level:** senior
- **Asked in:** [q-datacamp] ("13. How would you implement blue-green deployment?")
- **Key points:**
  - Two identical environments; traffic shifts from blue to green after green is tested; rollback is routing back to blue [aws-bg-intro].
  - Send a small fraction of production traffic first ("canary analysis") before the full switch [aws-bg-intro].
  - Decouple schema changes: additive and backward compatible before the code switch, deletive after [aws-bg-schema].
  - Workflow: build once, deploy to green in a job with `environment: production` (reviewers or wait timer), switch traffic in a later `needs` job [ws-environment] [environments-reviewers].
  - Serialize production deploys with a concurrency group and no cancellation [ws-concurrency].
- **Follow-up:** The new version adds a NOT NULL column. What breaks? *Blue still writes rows without it, so the schema change is not backward compatible; add it nullable first and tighten after blue is gone [aws-bg-schema].*

#### S8. Rolling update vs canary: pick one and automate the rollback
- **Level:** senior
- **Asked in:** [q-datacamp] ("14. What is a rolling update vs. a canary release?")
- **Key points:**
  - Canary shifts a first increment, then the rest after a bake time, for example `CodeDeployDefault.ECSCanary10Percent5Minutes` [codedeploy-configs].
  - Linear shifts equal increments on an interval, for example `ECSLinear10PercentEvery1Minutes`; all-at-once shifts everything [codedeploy-configs].
  - Automatic rollback on deployment failure or when an alarm threshold is met deploys the last known good revision [codedeploy-rollback].
  - A rollback is a new deployment with a new id, not a restore [codedeploy-rollback].
  - The GitHub side: one deploy job per environment, gated by protection rules, passing the image tag via job outputs [ws-environment] [ws-job-outputs].
- **Follow-up:** Why can a Network Load Balancer limit your ECS options? *With an NLB only `CodeDeployDefault.ECSAllAtOnce` is supported [codedeploy-configs].*

#### S9. The migration succeeded but the app deploy failed, leaving prod broken
- **Level:** senior
- **Asked in:** [q-adhd-debug] ("the database migration succeeds, but the application deployment fails.")
- **Key points:**
  - Make migrations backward compatible (expand first, contract later) so old code runs on the new schema [aws-bg-schema].
  - Order jobs with `needs`; a rollback job uses `if: failure()` on the deploy [ws-needs] [expr-status].
  - Re-runs of failed jobs reuse the same commit and outputs of jobs not re-run [rerun].
  - Keep the deployable artifact past the default retention for rollback (registry or longer retention) [repo-actions-settings].
  - Serialize prod deploys with `concurrency` and never `cancel-in-progress` on them [ws-concurrency].
- **Follow-up:** Why is "just re-run the deploy job" not always safe? *It re-runs against the original SHA, and dependants re-run too; if the migration is not idempotent it runs twice [rerun] [unverified: idempotency point].*

#### S10. Public repo, self-hosted runners, PRs from strangers. What is your runner security model?
- **Level:** senior
- **Asked in:** [q-yorke] ("What are the security best practices when using self-hosted runners, especially with public repositories or PRs from forks?")
- **Key points:**
  - Fork PR workflows need approval: by default all first-time contributors; stricter "all external contributors" is available [repo-actions-settings].
  - Self-hosted runners are not isolated like hosted ones, so treat environment secrets on them with care [environments-secrets].
  - Use isolated, ephemeral runners, especially self-hosted [pr-target].
  - On self-hosted runners `GITHUB_TOKEN` refreshes for up to 24 hours while jobs can run 5 days [github-token] [limits].
  - A called reusable workflow can use the caller's self-hosted runners only when both have the same owner [reusable-ref-limits].
- **Follow-up:** A contributor with one merged typo fix opens a malicious PR. Does approval stop it? *No: users with any previously merged commit or PR skip first-time approval [repo-actions-settings].*

#### S11. How do you test workflow changes before they hit 50 repos, without pushing and praying?
- **Level:** senior
- **Asked in:** [q-adhd-reusable] ("Design a testing strategy that verifies a new reusable workflow version doesn't break existing callers."); [q-adhd-reusable] ("Design a GitHub Action that validates reusable workflow syntax")
- **Key points:**
  - actionlint: syntax, expression types, context availability, injection, permissions, local caller and callee contracts, offline [al-checks] [al-reusable-all].
  - Its action-input checks only cover major-version refs like `@v4` [al-popular]. The docs do not mention SHA refs; "not SHA pins" comes from a local test with actionlint 1.7.12 (see Part 4 (a)) [source note: local test, not docs].
  - act runs workflows in Docker locally, including local and remote reusable workflows [act-readme] [act-reusable-src].
  - act ignores `concurrency`, `permissions`, `environment`, `timeout-minutes`, `continue-on-error` and has no OIDC URL [act-not-supported].
  - Once a dispatch workflow has run, it can be dispatched on any branch to test a change for real [ev-workflow_dispatch].
- **Follow-up:** Can act prove your environment approval works? *No: `job.environment` is ignored and environment-scoped secrets are not supported [act-not-supported].*

## Part 3: Lab ideas

12 Labs, 3 of them on reusable workflows (L10 to L12), each with a caller and a callee. Every Lab is graded offline by `check.sh`.

### Shared design for the CI/CD Track

**Example App.** A tiny Python service that needs only the standard library (for example `app/app.py` plus `app/test_app.py` run with `python -m unittest`), so tests can run with no internet if a Lab uses act. Each Lab's `files/` holds the repo as the Learner sees it: `app/`, `.github/workflows/*.yml`, sometimes `.github/actions/*/action.yml`, `trust-policy.json` or `action-shas.txt`. `editorFiles` lists the workflow files the Lab is about. (`exampleApp: true` copies it to `/lab/app`, as in the Docker Track.)

**Grader, measured on this host.** Neither the Lab sandbox image (`docker:dind`, Alpine) nor `python:3.12-slim` has PyYAML; the `rhysd/actionlint:1.7.12` image (Alpine, 72.4 MB, already on the host) has `actionlint`, `shellcheck`, `pyflakes`, `python3` and `tar` but no PyYAML either [measured]. A pure-Python PyYAML copied in as a folder and loaded with `sys.path.insert(0, "vendor")` worked inside that image. One `docker run -i --rm --network none` with the files streamed in as tar ran actionlint and a Python check in about 5 s [measured]. So:
- `setup.sh`: `docker pull -q rhysd/actionlint:1.7.12` through the hubmirror, as the Docker Labs pull their bases.
- Grader files live in a hidden `.grader/` folder in the starting files: the vendored `yaml/` package (pure Python, the `.so` removed) and one shared `checks.py` with helpers (load workflow, resolved permissions per job, list every `uses:`). This placement is a design choice for the Track, not something the spec decides yet [design inference]. Alternative: a static `yq` binary.
- `check.sh` (same conventions as `tracks/docker/labs/*/check.sh`: one JSON `Result` per line on stdout, the same ids on every run, details to stderr, `exit 0`):

```sh
#!/bin/sh
# One JSON Result per line on stdout. The grader runs offline in the actionlint image pulled by setup.sh.
cd /lab
tar -c .github .grader $EXTRA_FILES 2>/dev/null |
  docker run -i --rm --network none --entrypoint sh rhysd/actionlint:1.7.12 \
    -c 'cd "$(mktemp -d)" && tar -x && mkdir .git && python3 -I .grader/lab.py'
exit 0
```

The `mkdir .git` matters: without a `.git` folder, actionlint skips the caller-side checks of local reusable workflows and exits 0 (see Part 4 (a)) [measured]. `lab.py` prints the `Result` lines. Its first criterion is always `lint`: run `actionlint -shellcheck= -pyflakes= -format '{{json .}}' <files>` and pass on an empty list; on failure put the first error's `message` and `filepath`/`line` into the `Result`. Every other criterion is a structural assertion on the parsed YAML, and each one is computed even when `lint` fails (actionlint can hide errors behind a syntax error, see Part 4). Remember `d.get("on", d.get(True))`: PyYAML loads the key `on` as `True` [measured].

Self-test: the untouched files must fail at least one criterion, and the Solution overlay must pass all of them, as the spec's self-test requires.

### L1. Write the first CI workflow (Beginner, lab)
- **id:** `cicd-first-workflow`; `editorFiles: [.github/workflows/ci.yml]`
- **Task (Learner reads):** "`/lab` is the Example App's repo with no CI. Write `.github/workflows/ci.yml` that runs the unit tests (`python -m unittest discover -s app`) on every pull request and on pushes to `main`. Use `ubuntu-latest`, check out the code first, and stop a hung run after 10 minutes."
- **Starting files:** `app/app.py`, `app/test_app.py`, an empty `.github/workflows/ci.yml` (just a comment).
- **Passing looks like:** `on: {push: {branches: [main]}, pull_request: {}}`, one job with `runs-on`, `timeout-minutes: 10`, steps `actions/checkout@...` then the test command.
- **check.sh criteria:** `lint` (actionlint clean); `triggers` (`pull_request` present and `push.branches` contains `main`); `checkout-first` (first step `uses` starts with `actions/checkout@`); `runs-tests` (some `run` contains `unittest`); `timeout` (`timeout-minutes` set and at most 30 on every job). Facts: [ev-pull_request] [ws-job-timeout].

### L2. Fix the triggers that never fire (Beginner, Break-and-fix)
- **id:** `cicd-fix-triggers`; `editorFiles: [.github/workflows/ci.yml]`
- **Task:** "CI should run for pull requests and pushes to `main` that touch `app/**` or the workflow file, never for docs-only changes, plus a weekly dependency audit. Today it fails validation and runs too often."
- **Starting files:** `ci.yml` with `branches` and `branches-ignore` on `push`, `paths` and `paths-ignore` on `pull_request`, and `cron: '*/2 * * * *'`.
- **Passing looks like:** `branches: [main]`; `paths: ['app/**', '.github/workflows/ci.yml']` on both events (or `'!docs/**'` after a positive pattern); one weekly cron.
- **check.sh criteria:** `lint` (actionlint reports all three starting bugs [measured]); `branch-filter` (no event has both `branches` and `branches-ignore`); `path-filter` (both events include `app/**` and the workflow file; no event has both `paths` and `paths-ignore`); `docs-skipped` (a docs-only path list does not match the filters: evaluate the globs on `docs/readme.md`, `app/x.py` and `app/sub/x.py` with a small glob-to-regex function in `lab.py` that follows GitHub's rules, where `*` does not match `/` and `**` matches anything including `/` [ws-filter-cheatsheet] [source note: read from a page summary, not an exact quote]. Do not use Python's `fnmatch`: its `*` matches `/`, so `app/*` would wrongly cover `app/sub/x.py`); `schedule` (exactly one cron whose minute field is a single number). Facts: [ws-branches] [ws-paths] [ws-schedule].

### L3. Add a test matrix (Beginner, lab)
- **id:** `cicd-matrix`; `editorFiles: [.github/workflows/ci.yml]`
- **Task:** "Run the tests on Python 3.11, 3.12 and 3.13 on Linux, and on 3.13 only on Windows. Add 3.14 on Linux as experimental: it may fail without failing the run. One failing version must not cancel the others."
- **Starting files:** single-version `ci.yml` using `actions/setup-python@<sha>` with `python-version: '3.12'`.
- **Passing looks like:** `matrix: {os: [ubuntu-latest, windows-latest], python: ['3.11','3.12','3.13']}` with `exclude` for Windows 3.11 and 3.12, `include` of `{os: ubuntu-latest, python: '3.14', experimental: true}`, `fail-fast: false`, `continue-on-error: ${{ matrix.experimental == true }}` (or similar), `python-version: ${{ matrix.python }}`.
- **check.sh criteria:** `lint`; `combinations` (expand the matrix in Python with the documented rules: product, then `exclude` with partial match, then `include` [ws-matrix-exclude] [matrix-howto-include], and compare to the expected 5 combinations); `no-fail-fast` (`strategy.fail-fast` is `false`); `experimental-allowed` (`continue-on-error` is an expression that references `matrix`); `uses-matrix` (the setup step's `python-version` references `matrix.`). Facts: [ws-fail-fast].

### L4. Least-privilege permissions (Intermediate, Break-and-fix)
- **id:** `cicd-least-privilege`; `editorFiles: [.github/workflows/ci.yml]`
- **Task:** "A review flagged `permissions: write-all`. Jobs: `test` only reads code, `comment` posts a PR comment, `release` uploads a release asset. Give each job only what it needs, and nothing by default."
- **Starting files:** `ci.yml` with top-level `permissions: write-all` and three jobs.
- **Passing looks like:** top-level `permissions: {contents: read}` (or `{}`), `comment: {pull-requests: write}`, `release: {contents: write}`.
- **check.sh criteria:** `lint` (also catches misspelled scopes and values [measured]); `top-level-minimal` (top-level `permissions` present and grants no `write`, not `write-all`); `test-read-only` (resolved permissions of `test` contain no `write`); `comment-scope` (resolved `comment` has `pull-requests: write` and no other `write`); `release-scope` (resolved `release` has `contents: write` and no other `write`). Resolution rule: job `permissions` configures a different set of permissions for that job [ws-job-permissions], and listing any scope sets the rest to `none` [ws-permissions]. That a job block fully replaces (rather than merges with) the workflow block is how `lab.py` should resolve it, but the docs do not say "replaces" in those words [unverified].

### L5. Cancel stale runs and cache dependencies (Intermediate, lab)
- **id:** `cicd-speed-up-ci`; `editorFiles: [.github/workflows/ci.yml]`
- **Task:** "Each push to a PR starts a new run while the old one keeps going, and every run reinstalls dependencies from scratch. Cancel superseded runs on pull requests (never on `main`), and cache pip downloads keyed on `requirements.txt`, with a fallback to the newest older cache."
- **Starting files:** `ci.yml` with no `concurrency` and a plain `pip install -r requirements.txt`; `requirements.txt`.
- **Passing looks like:** `concurrency: {group: '${{ github.workflow }}-${{ github.head_ref || github.ref }}', cancel-in-progress: '${{ github.event_name == ''pull_request'' }}'}`; either `actions/setup-python` with `cache: pip` and `cache-dependency-path`, or `actions/cache` with `key: pip-${{ runner.os }}-${{ hashFiles('requirements.txt') }}` and `restore-keys: pip-${{ runner.os }}-`.
- **check.sh criteria:** `lint`; `concurrency-group` (group references `github.workflow` and a ref, with a fallback such as `head_ref ||` [concurrency-howto]); `cancel-only-prs` (`cancel-in-progress` is an expression, not the literal `true`, and mentions `pull_request` or `refs/heads/main`); `cache-key` (an `actions/cache` key contains `hashFiles(` with `requirements.txt` and `runner.os`, or `setup-python` has `cache: pip`) [caching-matching] [caching-setup]; `restore-keys` (when `actions/cache` is used, a restore key is a prefix of the key up to the hash).

### L6. Pin every action by commit SHA (Intermediate, Break-and-fix)
- **id:** `cicd-pin-actions`; `editorFiles: [.github/workflows/ci.yml, .github/workflows/release.yml]`
- **Task:** "After a third-party action was compromised, security requires every action pinned to a full commit SHA, with the tag in a comment. `action-shas.txt` lists the approved SHA for each tag. Local actions stay as they are."
- **Starting files:** two workflows with `@v4`, `@main` and one `@v2.1.0`; `action-shas.txt` with `owner/repo@tag sha` lines (the sandbox has no GitHub to look them up).
- **Passing looks like:** `uses: actions/checkout@<40-hex> # v4`.
- **check.sh criteria:** `lint`; `all-pinned` (every remote `uses:` matches `^[^./][^@]*@[0-9a-f]{40}$`, local `./` paths and `docker://` exempt) [secure-use-third-party]; `approved-shas` (each SHA appears in `action-shas.txt` for that action, so no invented SHAs); `inputs-still-valid` (structural check of the `with:` keys against a small allow-list per action in `lab.py`, because actionlint stops checking inputs of SHA-pinned actions [al-popular] [measured]).
- **Interview link:** S5.

### L7. Make the fork-PR workflow safe (Senior, Break-and-fix)
- **id:** `cicd-safe-pr-target`; `editorFiles: [.github/workflows/pr.yml, .github/workflows/pr-comment.yml]`
- **Task:** "`pr.yml` uses `pull_request_target`, checks out the PR head and runs the tests, then comments the result with a write token. It also echoes the PR title in a shell step. Make it safe: untrusted code must run without secrets and with a read-only token; only the commenting part may have `pull-requests: write`, and it must never run PR code."
- **Starting files:** `pr.yml` (vulnerable); an empty `pr-comment.yml`.
- **Passing looks like:** `pr.yml` on `pull_request` with `permissions: {contents: read}`, runs tests, uploads a small results artifact (PR number and pass/fail); `pr-comment.yml` on `workflow_run` (`workflows: [PR]`, `types: [completed]`) with `pull-requests: write` and `actions: read`, downloads the artifact with `actions/download-artifact` using `github-token: ${{ github.token }}` and `run-id: ${{ github.event.workflow_run.id }}` (`run-id` defaults to the current run, and a download from another run needs `github-token`, whose example comment asks for `actions:read`) [download-artifact], treats it as data, posts the comment; the PR title passes through `env:`.
- **check.sh criteria:** `lint` (flags `${{ github.event.pull_request.title }}` in `run:` [al-untrusted] [measured]); `untrusted-unprivileged` (every workflow that checks out PR code runs on `pull_request` and grants no `write`); `no-pr-head-checkout` (no workflow on `pull_request_target` or `workflow_run` has an `actions/checkout` whose `ref` or `repository` mentions `github.event.pull_request.head` or `github.event.workflow_run.head`) [pr-target] [securitylab-pwn]; `privileged-minimal` (the privileged workflow has `pull-requests: write` and no other `write`; `actions: read` is allowed, and is needed for the cross-run download); `no-inline-untrusted` (no `run:` contains `github.event.pull_request.title`, `.body` or `github.head_ref`) [al-untrusted]. GitHub's secure-use page shows only the PR title as an example; actionlint's docs hold the list of untrusted inputs.
- **Interview link:** S4.

### L8. Deploy to AWS with OIDC behind an environment (Senior, lab)
- **id:** `cicd-oidc-deploy`; `editorFiles: [.github/workflows/deploy.yml, trust-policy.json]`
- **Task:** "`deploy.yml` uses `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` secrets. Switch to OIDC with role `arn:aws:iam::123456789012:role/gha-deploy`. Only the `deploy` job may request a token, it must use the `production` environment and run only after `test` on `main`. Then fix `trust-policy.json` so only this repo's `production` environment can assume the role (repo `example-org/example-app`)."
- **Starting files:** `deploy.yml` with long-lived keys and `permissions: write-all`; `trust-policy.json` with `"token.actions.githubusercontent.com:sub": "repo:example-org/*"` under `StringLike` and no `aud`.
- **Passing looks like:** see the OIDC snippet in Part 1; trust policy `StringEquals` on `:aud` = `sts.amazonaws.com` and `:sub` = `repo:example-org/example-app:environment:production`. This name-based format fits repos created before July 15, 2026 that did not opt in to immutable subject claims. Newer or opted-in repos get a `sub` with owner and repository IDs; GitHub's AWS page shows that format only for a branch (`repo:octo-org@123456/octo-repo@456789:ref:refs/heads/octo-branch`) [oidc-aws], so `repo:example-org@<id>/example-app@<id>:environment:production` is [unverified]. The Lab text states that it assumes the name-based format.
- **check.sh criteria:** `lint`; `no-static-keys` (no `secrets.AWS_ACCESS_KEY_ID` or `aws-access-key-id:` input anywhere); `id-token-scoped` (resolved permissions: `id-token: write` on `deploy` only, plus `contents: read`) [oidc-aws] [ws-permissions]; `role-assumed` (`aws-actions/configure-aws-credentials` step has `role-to-assume` and `aws-region`); `gated` (`deploy` has `environment` named `production`, `needs: test`, and an `if` restricting to `refs/heads/main`) [ws-environment]; `trust-policy` (parse the JSON with stdlib: `aud` and `sub` both under `StringEquals`, `sub` equals the exact environment subject, no `*`; also accept the ID-based form `repo:example-org@<digits>/example-app@<digits>:environment:production`) [oidc-aws]. No AWS access is needed; nothing is deployed.
- **Interview link:** I9, S6.

### L9. Extract a composite action (Intermediate, lab)
- **id:** `cicd-composite-action`; `editorFiles: [.github/workflows/ci.yml, .github/actions/setup-app/action.yml]`
- **Task:** "Three jobs repeat the same four setup steps. Move them into a composite action at `.github/actions/setup-app` with an optional `python-version` input (default `3.12`) and use it from all three jobs."
- **Starting files:** `ci.yml` with the duplicated steps; empty `action.yml`.
- **Passing looks like:** the composite snippet in Part 1, adapted for Python; each job: checkout, then `uses: ./.github/actions/setup-app`.
- **check.sh criteria:** `lint` (actionlint checks local action inputs and action metadata [al-checks]); `action-metadata` (`name`, `description`, `runs.using == composite`) [metadata]; `shell-on-run` (every `run` step in the action has `shell`) [metadata-composite]; `input-default` (`inputs.python-version.default` is `'3.12'` and the action uses `inputs.python-version`); `used-everywhere` (each of the three jobs has a step `uses: ./.github/actions/setup-app` after a checkout step, and none still contains the old `pip install` step). Optional `runs` criterion with act (local composite actions run offline after a checkout step [measured]).

### L10. Turn the CI job into a reusable workflow with inputs (Intermediate, lab, reusable)
- **id:** `cicd-reusable-inputs`; `editorFiles: [.github/workflows/ci.yml, .github/workflows/python-ci.yml]`
- **Task:** "Other repos want the same test job. Move it from `ci.yml` into a reusable workflow `python-ci.yml` that takes `python-version` (string, required) and `run-lint` (boolean, default `true`). `ci.yml` calls it with `python-version: '3.12'`."
- **Starting files:** caller `ci.yml` with the full job inline; callee `python-ci.yml` containing only `on: {}` and a comment.
- **Passing looks like:**

```yaml
# python-ci.yml (callee)
on:
  workflow_call:
    inputs:
      python-version: { type: string, required: true }
      run-lint: { type: boolean, default: true }
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<sha>
      - uses: actions/setup-python@<sha>
        with: { python-version: '${{ inputs.python-version }}' }
      - if: ${{ inputs.run-lint }}
        run: python -m pyflakes app
      - run: python -m unittest discover -s app
```

```yaml
# ci.yml (caller)
on: [push, pull_request]
jobs:
  ci:
    uses: ./.github/workflows/python-ci.yml
    with: { python-version: '3.12' }
```

- **check.sh criteria:** `lint` (reports undefined or missing inputs, a `runs-on` on the calling job, and typos in `inputs.*` [al-reusable-all] [measured]); `callee-inputs` (`on.workflow_call.inputs.python-version.type == 'string'` and `required` true; `run-lint.type == 'boolean'` and `default` true) [ws-workflow_call]; `callee-uses-inputs` (the callee references `inputs.python-version` and `inputs.run-lint`); `caller-calls` (a caller job has `uses: ./.github/workflows/python-ci.yml`, `with.python-version` set, and no `runs-on` or `steps`) [reuse-howto-call] [reusable-ref-keywords]; `no-duplicate` (the caller no longer contains the test steps).

### L11. Secrets into a reusable workflow: `inherit` vs explicit (Senior, Break-and-fix, reusable)
- **id:** `cicd-reusable-secrets`; `editorFiles: [.github/workflows/release.yml, .github/workflows/publish.yml]`
- **Task:** "`release.yml` calls `publish.yml` with `secrets: inherit`, so the callee could read every org, repo and environment secret, and the publish step fails because the registry host comes from the caller's workflow-level `env`. Pass only `REGISTRY_TOKEN`, declared as a required secret `registry-token` in the callee, and pass the registry host as an input. Give the calling job only `contents: read` and `packages: write`." (The docs give no naming rule for `on.workflow_call.secrets.<secret_id>`; GitHub's own examples use hyphenated input ids such as `config-path`, so `registry-token` should work [unverified]. Use `registry_token` to avoid the question.)
- **Starting files:** caller with workflow-level `env: {REGISTRY: ghcr.io}`, `secrets: inherit`, no `permissions`; callee reading `${{ env.REGISTRY }}` and `${{ secrets.REGISTRY_TOKEN }}` and declaring no `secrets:`.
- **Passing looks like:** callee `on.workflow_call.secrets.registry-token.required: true` and `inputs.registry` (string); callee uses `secrets.registry-token` and `inputs.registry`; caller `secrets: {registry-token: '${{ secrets.REGISTRY_TOKEN }}'}`, `with: {registry: ghcr.io}`, `permissions: {contents: read, packages: write}`.
- **check.sh criteria:** `lint` (with a `secrets:` block declared, actionlint types `secrets.*` in the callee and reports secrets the caller does not pass [al-reusable-all]); `no-inherit` (no calling job has `secrets: inherit`); `secret-declared` (callee declares `registry-token` with `required: true`) [ws-workflow_call]; `secret-passed` (caller passes exactly `registry-token`, from `secrets.REGISTRY_TOKEN`); `no-caller-env` (callee does not reference `env.REGISTRY`; it uses `inputs.registry` and the caller passes `with.registry`, because workflow-level `env` is not passed to called workflows [reusable-ref-limits]); `caller-permissions` (the calling job's `permissions` are exactly `contents: read` and `packages: write`; the callee's jobs can only keep or reduce them [reusable-ref-permissions]).
- **Interview link:** I7, I10.

### L12. Get the image tag back from a reusable workflow (Senior, lab, reusable)
- **id:** `cicd-reusable-outputs`; `editorFiles: [.github/workflows/ci.yml, .github/workflows/build.yml]`
- **Task:** "`build.yml` computes the image tag in a step, but `ci.yml`'s `deploy` job prints an empty tag. Expose the tag as the reusable workflow output `image-tag` and use it in `deploy`."
- **Starting files:** callee with the step output (`echo "tag=..." >> "$GITHUB_OUTPUT"`) but no job `outputs` and no `on.workflow_call.outputs`; caller `deploy` reading `${{ needs.build.outputs.tag }}`.
- **Passing looks like:** the reusable-workflow callee and caller snippets at the end of Part 1.
- **check.sh criteria:** `lint` (types `needs.build.outputs` from the callee and reports an undefined output name [al-reusable-all] [measured]); `job-output` (callee job has `outputs.tag` from `steps.<id>.outputs.tag`) [ws-job-outputs]; `workflow-output` (`on.workflow_call.outputs.image-tag.value` references `jobs.<job>.outputs.tag`) [ws-workflow_call-outputs]; `caller-reads` (deploy has `needs: build` and reads `needs.build.outputs.image-tag`) [reuse-howto-outputs]; optional `tag-reaches-deploy`: run act with `-P ubuntu-latest=python:3.12-slim --pull=false --action-offline-mode --no-cache-server` and pass if the deploy job's log shows the expected tag. The same shape (local callee, output to a downstream job) passed in act in about 14 to 20 s on this host [measured]. Needs the act binary and the Python image in the sandbox; set `checkTimeoutSeconds: 120`, as Part 4 recommends (the spec's default is 180 s).

### Coverage
| Topic | Labs |
| --- | --- |
| Triggers and filters | L1, L2 |
| Matrix | L3 |
| Permissions, GITHUB_TOKEN | L4, L7, L8, L11 |
| Concurrency, caching | L5 |
| Supply chain (SHA pinning, pull_request_target, injection) | L6, L7 |
| OIDC, environments | L8 |
| Composite actions | L9 |
| Reusable workflows: inputs, secrets, outputs | L10, L11, L12 |

## Part 4: Grading options

The existing [linter-toolchain.md](../../devops-trainer-mvp/research/linter-toolchain.md) already settled the editor side: actionlint 1.7.12 as a static binary in the backend image, run on type-ahead with `-shellcheck= -pyflakes=` (about 70 to 95 ms) and with shellcheck on demand, `-format '{{json .}}'` for `Result`-shaped output, and SchemaStore `github-workflow.json` and `github-action.json` vendored for monaco-yaml completion. That note is not repeated here. This part is about grading a Lab in `check.sh`, on a machine with no GitHub access and about 8 GB RAM.

All `[measured]` results below came from actionlint 1.7.12 (`linux_amd64` release binary, 6,074,530 bytes) and Python `jsonschema` 4.10.3 with PyYAML 6.0.1, run in the scratchpad on 2026-12-13 against small caller and callee workflows.

### (a) actionlint

What it checks ([al-checks], 38 named checks): unexpected and missing keys, duplicate keys, expression syntax and **type checks** of `${{ }}` ("stricter than GitHub Actions runtime"), contexts and built-in functions, typing of `steps`, `matrix` and `needs` objects, **availability of contexts and special functions** per key, shellcheck and pyflakes on `run:`, **script injection** by untrusted inputs, `needs:` cycles and undefined jobs, matrix values (for example an `exclude` value that matches nothing), webhook event and `workflow_dispatch` validation, glob syntax, cron and IANA timezone, runner labels, `uses:` format, local action inputs, **popular action inputs**, outdated popular actions (old Node runtimes), shell names, id uniqueness, hardcoded credentials, env var names, **permissions** scopes and values, **reusable workflows**, id naming, deprecated workflow commands, constant `if:` conditions, action metadata, deprecated inputs and YAML anchors [al-checks].

Reusable workflows [al-reusable-all]: it type-checks `workflow_call` input definitions and defaults, the calling-job keys, the `uses:` format, that a local callee file exists, types of `inputs.*` and `secrets.*` in the callee, required, optional and undefined inputs and secrets at the caller, and the type of `needs.<job>.outputs` downstream. The caller-side input, secret and output checks "only work with local reusable workflow (it starts with `./`)" [al-reusable-all]. For `secrets: inherit` it assumes a callee with no `secrets:` block inherits [al-reusable-all].

Offline behaviour: the popular-actions data set is embedded in the binary, so action inputs are checked "without fetching any `action.yml` of the actions from the remote" [al-popular]. No network was used in any run here [measured].

Measured on this host [measured]:
- Caller with `node_version` (typo), no required input, no required secret: three `[workflow-call]` errors, plus `context "env" is not allowed here` for `with: ${{ env.NODE }}`.
- Callee using `inputs.node-versio`: `property "node-versio" is not defined in object type {node-version: string}`.
- Downstream `needs.call2.outputs.tag` when the callee declares `image-tag`: `property "tag" is not defined in object type {image-tag: string}`.
- `actions/checkout@v4` with `reff:`: `input "reff" is not defined`.
- `contents: raed` and `id-token: read`: both flagged under `[permissions]`. A `matrix.exclude` value not in the matrix: flagged. `actions/checkout@v3`: flagged as too old a runtime.
- `${{ github.event.pull_request.title }}` and `${{ github.head_ref }}` in `run:`: flagged as untrusted.
- Run time: about 3 ms for two files without shellcheck.

Limits found [measured]:
- **SHA-pinned actions lose action-input checking.** `actions/cache@<40-hex>` with a misspelled `keyz:` and no `key:` gave no error. The docs confirm only major-version refs like `@v4` are in the data set [al-popular]. A Lab that requires SHA pins therefore cannot also rely on actionlint for that action's inputs.
- **Nothing enforces pinning, least privilege or safe triggers.** No error for a tag-pinned action, for a missing `permissions:` block, or for `pull_request_target` checking out `github.event.pull_request.head.sha`. These need structural checks in `check.sh` (actionlint has no rule for them in [al-checks]).
- **A syntax error can hide other errors in the same job.** With `runs-on:` on a calling job, actionlint reported only that, and the missing input and secret errors for that job appeared only after it was removed. A second error in the same `run:` line (an undefined output) also hid the injection error until it was fixed. So a `check.sh` must not assume one actionlint pass lists everything; grade structure separately.
- `timeout-minutes: 400` on a job gave no error, and `node-version: 20` (number) to a `string` input gave no error.
- **Without a `.git` folder, the reusable-workflow caller checks are silently skipped.** A caller that omitted a required input and a required secret of a local callee gave no error and exit 0 when the files were passed explicitly with no `.git`; after `mkdir .git` (an empty folder is enough) the same run reported both `[workflow-call]` errors and exit 1 [measured, re-run 2026-12-14]. With no `.git` and no file arguments, actionlint exits 3 ("no project was found in any parent directories") [measured]. So a grader must pass the files explicitly **and** create an empty `.git` first. `strategy` (with a matrix) and `concurrency` on a calling job passed cleanly [measured]. Exit codes: 0 no problem, 1 problems found, 2 invalid options, 3 fatal error [al-usage].

### (b) JSON schema (SchemaStore `github-workflow.json`)

The schema is draft-07, `$id` `https://json.schemastore.org/github-workflow.json`, 120,408 bytes on 2026-12-13 [schemastore-workflow]. Validators include `check-jsonschema` (0.40.0 on PyPI; its README lists a ready-made `check-github-workflows` pre-commit hook [check-jsonschema]) or ajv in the backend.

Measured with Python `jsonschema` [measured]:
- Caught: a misspelled job key (`timout-minutes`), `runs-on` on a job that also has `uses:`, invalid permission values.
- Missed: an undefined `needs:` job, undefined `github.nope` in an expression, `reff:` on `actions/checkout`, cross-file input and secret mismatches between caller and callee, script injection, `pull_request_target` misuse, `timeout-minutes: 400`, a non-matching `matrix.exclude`.
- Messages are vague: a bad job is reported as the whole job object "is not valid under any of the given schemas" (the schema uses `oneOf` for normal and calling jobs), with no line number unless mapped back through the YAML parser.
- Gotcha: **PyYAML (YAML 1.1) loads the key `on:` as boolean `True`**, so a naive Python check reports "'on' is a required property". Any Python `check.sh` must read `d.get("on", d.get(True))`. `check-jsonschema` uses ruamel.yaml (YAML 1.2), which keeps `on` as a string [unverified for check-jsonschema; not run here].

Verdict: the schema is the right tool for editor completion and hover (already decided in linter-toolchain.md) but adds nothing for grading that actionlint does not already catch with better messages and line numbers.

### (c) Structural checks of the parsed YAML in `check.sh`

`yq` or a short Python script with PyYAML asserts what the Lab is about, which neither tool above can express: "every `uses:` matches `@[0-9a-f]{40}`", "workflow-level `permissions` exists and grants no `write`", "the `deploy` job has `environment: production` and `needs: test`", "callee declares `on.workflow_call.inputs.node-version.type == string`", "caller job `uses: ./.github/workflows/build.yml` and passes `with.node-version`", "no step under `pull_request_target` checks out `github.event.pull_request.head.*`". PyYAML is on this host (6.0.1), but not in `docker:dind`, `python:3.12-slim` or `rhysd/actionlint:1.7.12` [measured]; Part 3 vendors it.

Strengths: exact, fast, offline, one criterion per assertion with its own message, which maps one to one onto the `Result` lines that `tracks/docker/labs/*/check.sh` prints. Weaknesses: it checks shape, not behaviour, so a Lab must state the expected shape clearly enough that equivalent correct answers pass (for example accept `permissions` at workflow or job level). Write assertions against semantics (resolved permissions per job) rather than text.

### (d) Running workflows locally with nektos/act

How it works: act reads `.github/workflows/`, uses the Docker API to pull or build images, and runs a container per job [act-readme]. Latest release v0.2.99 (2026-11-28), Linux x86_64 tarball 8,491,994 bytes [act-releases].

Not supported or ignored [act-not-supported]: `concurrency`, `run-name`, step summaries, problem matchers, annotations, an incomplete `github` context, step cancellation, `job.permissions`, `job.timeout-minutes`, `job.continue-on-error`, the OIDC URL ("Openid Connect url is not defined"), and `job.environment` (so no environment-scoped secrets and no approvals). The support matrix (marked work in progress) also lists `services`, step `continue-on-error` and `timeout-minutes` as unchecked; matrix resolution "does not match one on GHA", `fail-fast` "won't actually fail fast", and `max-parallel` has incomplete support [act-support-matrix] [unverified: the support matrix page returned HTTP 404 on 2026-12-14, so these statements have no live source].

Reusable workflows: act has both a local and a remote reusable workflow executor; remote ones are cloned from `https://github.com` [act-reusable-src]. So local `./.github/workflows/x.yml` callees run offline, remote ones need GitHub.

Artifacts and cache: the artifact server is not started by default; `--artifact-server-path` enables it, and upload/download-artifact v3 and v4 work within one run [act-usage-artifacts]. A cache server is on by default (`--no-cache-server` disables it, `--cache-server-path` sets storage) [act-root-go].

Docker images [act-runners] [act-root-go]: Micro (`node:16-buster-slim`, under 200 MB, NodeJS only, "doesn't work with all actions"), Medium (`catthehacker/ubuntu:act-latest`, about 500 MB), Large (`catthehacker/ubuntu:full-latest`, about 17 GB download and 53.1 GB storage, 75 GB free disk needed). Any image can be mapped with `-P ubuntu-latest=<image>`.

Network: `--pull` defaults to true and pulls the image every run; `--pull=false` uses a local image [act-runners]. `--action-offline-mode` stops pulling existing images and stops failing when a cached action cannot reach GitHub, but still pulls missing actions and images, so "act will work offline if it has at least ran once while you are online" [act-usage-offline]. `--local-repository owner/repo@ref=/path` replaces a remote action or workflow with a local folder [act-root-go]. **Every remote `uses:` (for example `actions/checkout@...`) needs GitHub access unless it was cached in a previous online run or replaced with `--local-repository`.**

Measured on this host [measured] (act v0.2.99, extracted binary 21,954,722 bytes, host Docker, no remote actions fetched): a caller with a 2-way matrix job, a call to a local callee `./.github/workflows/callee.yml` whose job runs a local composite action, and a downstream job that asserts `needs.call.outputs.msg`.
- `-P ubuntu-latest=node:22-alpine` failed: the image has no `bash`, and act runs `run:` steps with `bash -e` (exit 127). Use a Debian-based image.
- `-P ubuntu-latest=python:3.12-slim --pull=false --action-offline-mode --no-cache-server`: all four jobs passed, including the output flowing callee to caller, in **about 14 to 20 s wall time** (each job starts its own container).
- A local action (`uses: ./.github/actions/hello`) failed with "failed to read 'action.yml'" until the job had a checkout step. With `uses: actions/checkout@v4`, act did **not** fetch the action: it logged `docker cp src=<repo>/.` and succeeded in 24 ms. So checkout of the repo under test works offline in act; any other remote action does not.
- Not tried: act inside the Lab sandbox (Sysbox dind with 1 GB memory). The sandbox already has its own Docker engine and the hubmirror, so pulling `python:3.12-slim` there is the same path the Docker Track uses [unverified: not run in a sandbox].

### Recommendation

For CI/CD Labs on a machine with no GitHub access and about 8 GB RAM, grade in three layers inside `check.sh`, in this order, each printing its own `Result` lines:

1. **actionlint as the gate (criterion `lint`).** Run the binary with `-shellcheck= -pyflakes= -format '{{json .}}'` on the Learner's files passed explicitly, after creating an empty `.git` folder in the working directory (without it, actionlint skips the reusable-workflow caller checks and passes). Pass when the JSON array is empty; otherwise print the first error's `message`, `filepath` and `line` into the `Result`. This reuses the actionlint version and output shape already chosen in linter-toolchain.md, so the editor's type-ahead markers and the grade agree. Run the full version (with shellcheck) only if the Lab is about shell scripts. In the sandbox, run it from the `rhysd/actionlint:1.7.12` image (pulled through the hubmirror in `setup.sh`) with `--network none` and the files streamed in as tar, as described under "Shared design" in Part 3 (about 5 s per check on this host [measured]).
2. **Structural assertions (one criterion per Lab goal).** A Python script in the same container (the image has `python3`; a vendored pure-Python PyYAML is needed, and mind `on:` loading as `True`) or a static `yq` checks the things actionlint does not: SHA pins, minimal `permissions`, `concurrency` group and `cancel-in-progress`, cache `key` built from `hashFiles` of the lockfile, `environment` on the deploy job, `id-token: write` only where needed, no checkout of PR head under `pull_request_target`, caller `uses: ./...` with the required `with:` and `secrets:`. These carry the Lab's real learning goals and give precise messages.
3. **act only for behaviour Labs, and only offline-safe ones.** Use act when the point is runtime behaviour that structure cannot prove, such as a job output or a reusable workflow output reaching a downstream job, `if: failure()` paths, or matrix expansion. Constrain those Labs to `run:` steps, local composite actions, local reusable workflows and `actions/checkout` (which act copies locally). Map `-P ubuntu-latest=python:3.12-slim` (already in the mirror for the Docker Track), pass `--pull=false --action-offline-mode --no-cache-server`, and set `checkTimeoutSeconds` to about 120. Do not use act for `concurrency`, `permissions`, `environment`, OIDC, `timeout-minutes` or `continue-on-error` Labs, because act ignores them [act-not-supported]. Never use the Large image (75 GB free disk).

Skip JSON schema validation in `check.sh`: everything it caught in testing, actionlint also caught with better messages. Keep it in the editor only, as linter-toolchain.md decided.

Self-test fit: the untouched starting files must fail at least one criterion. For Break-and-fix Labs that is usually the actionlint gate; for "write it" Labs it is a structural criterion. Because actionlint can hide later errors in the same job behind a syntax error, do not make a structural criterion depend on actionlint passing; run both and report both.

---

## Sources

### Primary docs

- `ws-jobs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobs>
- `ws-jobid`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_id>
- `ws-needs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idneeds>
- `ws-runs-on`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idruns-on>
- `ws-job-timeout`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idtimeout-minutes>
- `ws-shell`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstepsshell>
- `ws-run`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstepsrun>
- `ws-branches`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpull_requestpull_request_targetbranchesbranches-ignore>
- `ws-paths`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpushpull_requestpull_request_targetpathspaths-ignore>
- `ws-schedule`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onschedule>
- `ws-dispatch-inputs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onworkflow_dispatchinputs>
- `ws-steps-uses`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstepsuses>
- `ws-env`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#env>
- `ws-matrix`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategymatrix>
- `ws-matrix-exclude`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategymatrixexclude>
- `ws-fail-fast`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategyfail-fast>
- `ws-max-parallel`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategymax-parallel>
- `ws-job-if`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idif>
- `ws-job-outputs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idoutputs>
- `ws-concurrency`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#concurrency>
- `ws-cache-mode`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idcache-mode>
- `ws-permissions`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#permissions>
- `ws-job-permissions`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idpermissions>
- `ws-environment`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idenvironment>
- `ws-workflow_call`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onworkflow_callinputs>
- `ws-workflow_call-outputs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onworkflow_calloutputs>
- `ws-job-uses`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_iduses>
- `ws-secrets-inherit`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idsecretsinherit>
- `ev-pull_request`: <https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request>
- `ev-pull_request_target`: <https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request_target>
- `ev-workflow_run`: <https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_run>
- `ev-schedule`: <https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule>
- `ev-workflow_dispatch`: <https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch>
- `limits`: <https://docs.github.com/en/actions/reference/limits>
- `matrix-howto-include`: <https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/run-job-variations#expanding-or-adding-matrix-configurations>
- `matrix-howto-output`: <https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/run-job-variations#using-an-output-to-define-two-matrices>
- `expr-status`: <https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#status-check-functions>
- `expr-literals`: <https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#literals>
- `expr-functions`: <https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#functions>
- `contexts`: <https://docs.github.com/en/actions/reference/workflows-and-actions/contexts>
- `contexts-availability`: <https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#context-availability>
- `contexts-steps`: <https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#steps-context>
- `concurrency-howto`: <https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency>
- `caching-inputs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#input-parameters-for-the-cache-action>
- `caching-matching`: <https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#cache-key-matching>
- `caching-restrictions`: <https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#restrictions-for-accessing-a-cache>
- `caching-limits`: <https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#usage-limits-and-eviction-policy>
- `caching-setup`: <https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#setup--actions-for-specific-package-managers>
- `artifacts-concept`: <https://docs.github.com/en/actions/concepts/workflows-and-actions/workflow-artifacts>
- `artifacts-howto`: <https://docs.github.com/en/actions/tutorials/store-and-share-data>
- `upload-artifact`: <https://github.com/actions/upload-artifact>
- `download-artifact`: <https://github.com/actions/download-artifact>
- `ws-filter-cheatsheet`: <https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#filter-pattern-cheat-sheet>
- `repo-actions-settings`: <https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository>
- `github-token`: <https://docs.github.com/en/actions/concepts/security/github_token>
- `secrets-concept`: <https://docs.github.com/en/actions/concepts/security/secrets>
- `secrets-ref`: <https://docs.github.com/en/actions/reference/security/secrets>
- `secure-use-secrets`: <https://docs.github.com/en/actions/reference/security/secure-use#use-secrets-for-sensitive-information>
- `secure-use-injection`: <https://docs.github.com/en/actions/reference/security/secure-use#good-practices-for-mitigating-script-injection-attacks>
- `secure-use-untrusted`: <https://docs.github.com/en/actions/reference/security/secure-use#mitigating-the-risks-of-untrusted-code-checkout>
- `secure-use-third-party`: <https://docs.github.com/en/actions/reference/security/secure-use#using-third-party-actions>
- `secure-use-dependabot`: <https://docs.github.com/en/actions/reference/security/secure-use#keeping-the-actions-in-your-workflows-secure-and-up-to-date>
- `secure-use-codeowners`: <https://docs.github.com/en/actions/reference/security/secure-use#using-codeowners-to-monitor-changes>
- `secure-use-scorecards`: <https://docs.github.com/en/actions/reference/security/secure-use#using-openssf-scorecards-to-secure-workflow-dependencies>
- `environments-reviewers`: <https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#required-reviewers>
- `environments-wait-timer`: <https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#wait-timer>
- `environments-branches`: <https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#deployment-branches-and-tags>
- `environments-custom-rules`: <https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#custom-deployment-protection-rules>
- `environments-secrets`: <https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#environment-secrets>
- `oidc-concept`: <https://docs.github.com/en/actions/concepts/security/openid-connect>
- `oidc-aws`: <https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws>
- `metadata`: <https://docs.github.com/en/actions/reference/workflows-and-actions/metadata-syntax>
- `metadata-composite`: <https://docs.github.com/en/actions/reference/workflows-and-actions/metadata-syntax#runs-for-composite-actions>
- `metadata-inputs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/metadata-syntax#inputs>
- `metadata-outputs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/metadata-syntax#outputs-for-composite-actions>
- `reusable-ref-limits`: <https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows#limitations-of-reusable-workflows>
- `reusable-ref-keywords`: <https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows#supported-keywords-for-jobs-that-call-a-reusable-workflow>
- `reusable-ref-permissions`: <https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows>
- `reuse-howto-call`: <https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#calling-a-reusable-workflow>
- `reuse-howto-inputs`: <https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#using-inputs-and-secrets-in-a-reusable-workflow>
- `reuse-howto-nested-secrets`: <https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#passing-secrets-to-nested-workflows>
- `reuse-howto-outputs`: <https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#using-outputs-from-a-reusable-workflow>
- `reuse-howto-nesting`: <https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#nesting-reusable-workflows>
- `reuse-howto-matrix`: <https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#using-a-matrix-strategy-with-a-reusable-workflow>
- `rulesets-require-workflows`: <https://docs.github.com/en/enterprise-cloud@latest/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets#require-workflows-to-pass-before-merging>
- `required-checks-skipped`: <https://docs.github.com/en/enterprise-cloud@latest/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#handling-skipped-but-required-checks>
- `al-checks`: <https://github.com/rhysd/actionlint/blob/main/docs/checks.md>
- `al-untrusted`: <https://github.com/rhysd/actionlint/blob/main/docs/checks.md#untrusted-inputs>
- `al-reusable`: <https://github.com/rhysd/actionlint/blob/main/docs/checks.md#check-workflow-call-syntax>
- `al-popular`: <https://github.com/rhysd/actionlint/blob/main/docs/checks.md#check-popular-action-inputs>
- `al-reusable-all`: <https://github.com/rhysd/actionlint/blob/main/docs/checks.md#check-inputs-and-secrets-in-workflow-call>
- `al-usage`: <https://github.com/rhysd/actionlint/blob/main/docs/usage.md>
- `schemastore-workflow`: <https://json.schemastore.org/github-workflow.json>
- `check-jsonschema`: <https://github.com/python-jsonschema/check-jsonschema>
- `act-readme`: <https://github.com/nektos/act>
- `act-releases`: <https://github.com/nektos/act/releases/tag/v0.2.99>
- `act-not-supported`: <https://nektosact.com/not_supported.html>
- `act-support-matrix`: <https://nektosact.com/support_matrix.html> (HTTP 404 on 2026-12-14)
- `act-runners`: <https://nektosact.com/usage/runners.html>
- `act-usage-offline`: <https://nektosact.com/usage/index.html#action-offline-mode>
- `act-usage-artifacts`: <https://nektosact.com/usage/index.html#action-artifacts>
- `act-root-go`: <https://github.com/nektos/act/blob/master/cmd/root.go>
- `act-reusable-src`: <https://github.com/nektos/act/blob/master/pkg/runner/reusable_workflow.go>
- `pr-target`: <https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target>
- `securitylab-pwn`: <https://securitylab.github.com/resources/github-actions-preventing-pwn-requests/>
- `rerun`: <https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs>
- `contexts-needs`: <https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#needs-context>
- `rulesets-status-checks`: <https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets#require-status-checks-to-pass-before-merging>
- `dorny`: <https://github.com/dorny/paths-filter>
- `aws-bg-intro`: <https://docs.aws.amazon.com/whitepapers/latest/blue-green-deployments/introduction.html>
- `aws-bg-schema`: <https://docs.aws.amazon.com/whitepapers/latest/blue-green-deployments/best-practices-for-managing-data-synchronization-and-schema-changes.html>
- `codedeploy-configs`: <https://docs.aws.amazon.com/codedeploy/latest/userguide/deployment-configurations.html>
- `codedeploy-rollback`: <https://docs.aws.amazon.com/codedeploy/latest/userguide/deployments-rollback-and-redeploy.html>

### Question wording sources (public pages)

Fetched 2026-12-13 and confirmed to contain the question or close wording:

- `q-bregman`: <https://github.com/bregman-arie/devops-exercises/blob/master/topics/cicd/README.md>
- `q-adhd-reusable`: <https://adhdecode.com/interviews/github-actions/reusable-workflows-composition/>
- `q-handbook-ci`: <https://hammadhaqqani.github.io/devops-interview-handbook/scenarios/ci-pipeline-optimization.html>
- `q-yorke`: <https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html>
- `q-adhd-security`: <https://adhdecode.com/interviews/github-actions/security-hardening-supply-chain/>
- `q-adhd-monorepo`: <https://adhdecode.com/interviews/github-actions/monorepo-path-filtering/>
- `q-adhd-secrets`: <https://adhdecode.com/interviews/github-actions/secrets-environments-deployment-rules/>
- `q-adhd-oidc`: <https://adhdecode.com/interviews/github-actions/oidc-cloud-authentication/>
- `q-adhd-caching`: <https://adhdecode.com/interviews/github-actions/caching-dependency-optimization/>
- `q-adhd-concurrency`: <https://adhdecode.com/interviews/github-actions/concurrency-groups-queue-management/>
- `q-adhd-debug`: <https://adhdecode.com/interviews/github-actions/debugging-and-troubleshooting/>
- `q-adhd-matrix`: <https://adhdecode.com/interviews/github-actions/matrix-builds-dynamic-strategy/>
- `q-datacamp`: <https://www.datacamp.com/blog/devops-interview-questions>
- `q-gh-44490`: <https://github.com/orgs/community/discussions/44490>
