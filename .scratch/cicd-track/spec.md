# Spec: CI/CD Track (GitHub Actions)

Status: needs-triage (draft of 2026-12-14; the three decisions under Decided Questions were chosen by the Learner, the rest awaits review)

Source: [cicd-research.md](research/cicd-research.md) (workflow syntax by Level, 30 Interview Questions, 12 Lab ideas, grading options; spot-checked against primary sources on 2026-12-14) and the actionlint notes in [linter-toolchain.md](../devops-trainer-mvp/research/linter-toolchain.md). This spec only adds to the [MVP spec](../devops-trainer-mvp/spec.md): everything there still holds for this Track unless a section below says otherwise. Vocabulary follows [GLOSSARY.md](../../GLOSSARY.md). Respect ADR 0001 (one Sysbox sandbox per Attempt) and ADR 0002 (the backend holds the Docker socket).

## Problem Statement

Senior DevOps interviews probe CI/CD through scenarios: a slow or flaky pipeline, a leaked secret, a compromised third-party action, a fork pull request that needs a write token, fifty repos that must share one pipeline. Answering well needs hands-on experience writing and fixing GitHub Actions workflow YAML: triggers, matrices, permissions, caching, environments, OIDC, composite actions and reusable workflows. The platform is local and offline, and it has no GitHub access, so workflows can never run on GitHub. Running them locally with nektos/act is possible but slow, untested in the 1 GB sandbox, and ignores much of what these Labs teach (permissions, environments, concurrency, OIDC). The Track has to grade workflow YAML statically, offline, and strictly enough that a Learner who passes really did what the Lab asked.

## Solution

A CI/CD Track in the existing app, with 12 Labs and 30 Interview Questions across the three Levels, using the same Lab lifecycle, check contract, self-test and learning path as the Docker Track. What is new:

- **A CI/CD sandbox image** with `actionlint`, `python3` with PyYAML, and `git`, plus a **shared grader library** that every Lab's `check.sh` uses. The backend builds it once, as it does the Terraform image.
- **Static grading in two layers:** actionlint as the first criterion, then one structural criterion per learning goal on the parsed YAML. No workflow is ever run.
- **actionlint as you type** for workflow files, including the cross-file checks between a caller and a local reusable workflow or composite action.
- **A small Example App**: a standard-library Python service with unit tests, so workflows have something realistic to build and test.

The Track stays offline once its sandbox image and the app image are built.

## User Stories

These add to the MVP's 64 stories; those still apply.

### Working in a Lab

1. As the Learner, I want my Lab folder to be a small repo (`.github/` with workflows and actions, `app/` with the Example App), so that I edit workflows exactly where GitHub expects them.
2. As the Learner, I want `actionlint` and `python3 -m unittest` to work in my terminal, so that I can lint my workflow and run the same tests it runs.
3. As the Learner, I want workflow problems flagged as I type (actionlint), with line and column, in the same results list as other linters, so that I catch mistakes before pressing Check.
4. As the Learner, I want a caller workflow flagged when it omits a required input or secret of a local reusable workflow, or passes one the callee does not declare, even when the callee is a different editor tab, so that the two files are checked together as GitHub would.
5. As the Learner, I want a broken local composite action reported on the `uses:` line of the workflow that calls it, so that I see the problem where it bites.
6. As the Learner, I want autocomplete and hover help for workflow and `action.yml` keys, so that I learn the syntax while I type.

### Checking

7. As the Learner, I want the first criterion of every Lab to be "actionlint reports no problems", with the first problem's message, file and line, so that a syntax or expression mistake is named precisely.
8. As the Learner, I want every other criterion checked even when actionlint fails, so that one mistake does not hide what else is left.
9. As the Learner, I want each criterion to test what the workflow means (for example the permissions a job ends up with), not its exact text, so that any correct answer passes.

### Content and self-test

10. As the Learner, I want the CI/CD Track to contain the 12 Labs and 30 Interview Questions in the syllabus below, so that it covers the most-asked GitHub Actions interview topics from Beginner to Senior.
11. As the Learner, I want a change to the shared grader library to make every CI/CD Lab stale until it passes self-test again, so that I never meet a Lab graded by an untested grader.

## Implementation Decisions

### CI/CD sandbox image
- `tracks/cicd/sandbox/Dockerfile` builds `FROM docker:dind`, like the Terraform image, using the classic builder (no BuildKit-only syntax). It adds:
  - `actionlint` 1.7.12, copied from `rhysd/actionlint:1.7.12` (`/usr/local/bin/actionlint`, a static Go binary);
  - `python3`, `py3-yaml` and `git` from Alpine packages (`docker:dind` is Alpine 3.25 and has no Python);
  - the shared grader library, copied to `/opt/cicd/`.
- `server/content.ts` adds `cicd` to `OWN_IMAGE` (shared by the sandbox code and the content hash). The image is built when missing and tagged by its folder's hash, so editing it rebuilds. Building needs Docker Hub and the Alpine package mirrors once; after that the Track works offline. Memory 1 GB and 1 CPU are unchanged.
- **The content hash covers the Track's sandbox folder.** `contentHash` adds `tracks/<track>/sandbox/` for Tracks in `OWN_IMAGE`, so editing the grader library or the image makes every Lab of that Track stale (story 11). The Terraform spec needs the same rule; whichever Track lands first adds it.

### Shared grader library
- `tracks/cicd/sandbox/grader/cicd.py`, installed as `/opt/cicd/cicd.py`. One copy for the Track, not one per Lab. It is the only Python a Lab's check imports.
- Helpers, each needed by several Labs:
  - `result(id, title, pass_, message=None, file=None, line=None)`: prints one `Result` line;
  - `criterion(id, title)`: a decorator that runs one check and prints its `Result`, turning any exception (unreadable file, missing key) into a failing `Result` with the message, so every run prints the same ids;
  - `load(path)`: parses YAML with PyYAML and maps the `True` key back to `on` (PyYAML reads `on:` as a boolean);
  - `lint(paths)`: copies `/lab/.github` into a temporary folder that holds an empty `.git`, runs `actionlint -shellcheck= -pyflakes= -format '{{json .}}'` on the paths, and returns the findings with temp-folder paths in messages rewritten to repo paths. Without the `.git` folder actionlint silently skips the caller checks of local reusable workflows (research Part 4 (a)), and a Learner might delete `/lab/.git`;
  - `uses_refs(doc)`: every `uses:` of steps and jobs, with its location;
  - `job_permissions(doc, job)`: the permissions a job ends up with. A job-level block applies instead of the workflow-level one, and any listed scope sets the unlisted ones to `none`; `read-all`, `write-all` and `{}` expand. (That a job block replaces rather than merges with the workflow block is how the docs read but is not stated verbatim; research Part 3, L4.);
  - `glob_match(pattern, path)`: GitHub filter-pattern rules, where `*` does not match `/` and `**` matches anything including `/`. Python's `fnmatch` is not used: its `*` matches `/`;
  - `expand_matrix(strategy)`: the combinations GitHub runs (product, then `exclude` by partial match, then `include`).
- `tracks/cicd/sandbox/grader/test_cicd.py` unit-tests these helpers with the standard library's `unittest`. The image build runs it (`RUN python3 -m unittest`), so a broken helper fails the build.

### Lab folder and script contract
- Unchanged from the MVP: `lab.yaml` keeps its schema and no image field. Every CI/CD Lab sets `exampleApp: true`.
- `setup.sh` runs `git init -q` in `/lab` (idempotent, as setup reruns on return), so `actionlint` in the terminal finds its project root. Nothing is pulled: no Lab uses Docker images.
- `check.sh` is a short shell wrapper around inline Python that imports `/opt/cicd/cicd.py`, prints one `Result` line per criterion and exits 0. Its first criterion is always `lint`: pass when `lint()` returns no findings, otherwise the first finding's message, file and line. Every other criterion is computed regardless of `lint`, because one actionlint error can hide others in the same job (research Part 4 (a)).
- Checks never run a workflow and never reach the network. Remote `uses:` are checked as text (for example a full 40-character SHA), never fetched.
- The default check timeout (180 s) stands; a check takes seconds.

### Example App
- `tracks/cicd/example-app/`, copied into `/lab/app`. A standard-library Python service in a few dozen lines: `app.py` with an HTTP handler for `/health`, `test_app.py` run by `python -m unittest discover -s app`, and a pinned `requirements.txt`. The requirements are never installed: they exist for the cache-key Lab.
- Unlike the Docker Track's Example App it has no database. Nothing runs a deployment, so a database would add nothing to grade. (GLOSSARY.md describes the Example App as having a database; that wording may need a "where the Track needs one" note.)

### Validation as you type
- `actionlint` 1.7.12 as a static binary in the app image (`COPY --from=rhysd/actionlint:1.7.12 /usr/local/bin/actionlint`), called directly like hadolint, never through `docker run`.
- `POST /api/validate` gains an optional `files` field: the current contents of the Lab's other editor files, unsaved tabs included. The editor sends them with every validation of a workflow or `action.yml` file. The request stays sandbox-free.
- For a path under `.github/workflows/` ending in `.yml` or `.yaml`, the backend writes the request's file and the `files` into a fresh temporary folder that holds an empty `.git`, runs `actionlint -shellcheck= -pyflakes= -format '{{json .}}'` on that path there (about 70 to 95 ms), maps findings to `Result` lines for that path, rewrites temp-folder paths in messages to repo paths, and deletes the folder. Without the `.git` folder and the sibling files, caller checks of local reusable workflows are silently skipped (research Part 4 (a); linter-toolchain.md).
- An `action.yml` gets no findings of its own: actionlint reports a broken local action on the calling workflow's `uses:` line (measured 2026-12-14). The editor therefore revalidates open workflow tabs when an `action.yml` tab changes.
- `monaco-yaml` gets two more vendored schemas from SchemaStore, for completion and hover only (validation stays off, as for Compose): `github-workflow.json` for `**/.github/workflows/*.{yml,yaml}` and `github-action.json` for `**/action.{yml,yaml}`. The JSON schema is not used for grading: in testing it caught nothing that actionlint missed (research Part 4 (b)).
- No shellcheck while typing. Self-test step 6 lints the Solution's workflow files as a set, with the same folder setup.

### Self-test
- Unchanged steps. Step 3 (the untouched state fails at least one criterion) is usually `lint` for Break-and-fix Labs and a structural criterion for the others.

### CI/CD Track syllabus

Order within each Level as listed. Scenario, starting files and criteria for every Lab are in research Part 3, with these changes: no Lab uses act (L9's and L12's optional act criteria are dropped), the grader is the shared library above instead of a per-Lab `.grader/` folder run in the `rhysd/actionlint` image, and PyYAML comes from the sandbox image instead of being vendored.

| Level | Lab (id) | Research | Kind | Check confirms |
|---|---|---|---|---|
| Beginner | Write the first CI workflow (`cicd-first-workflow`) | L1 | lab | lint clean; runs on `pull_request` and on pushes to `main`; checkout first; runs the unit tests; every job has a timeout of at most 30 minutes |
| Beginner | Fix the triggers that never fire (`cicd-fix-triggers`) | L2 | break-and-fix | lint clean; no event mixes `branches` with `branches-ignore` or `paths` with `paths-ignore`; `app/**` and the workflow file trigger CI and docs-only changes do not (by `glob_match`); one weekly schedule |
| Beginner | Add a test matrix (`cicd-matrix`) | L3 | lab | lint clean; the matrix expands to the 5 expected combinations; `fail-fast: false`; the experimental combination may fail; the setup step uses the matrix value |
| Intermediate | Least-privilege permissions (`cicd-least-privilege`) | L4 | break-and-fix | lint clean; no `write-all`; each job's resolved permissions grant exactly what it needs and no other `write` |
| Intermediate | Cancel stale runs and cache dependencies (`cicd-speed-up-ci`) | L5 | lab | lint clean; a concurrency group per workflow and ref with a fallback; cancellation only for pull requests; a cache key from `hashFiles` of `requirements.txt` and `runner.os` (or `setup-python` with `cache: pip`); a prefix restore key |
| Intermediate | Pin every action by commit SHA (`cicd-pin-actions`) | L6 | break-and-fix | lint clean; every remote `uses:` pinned to a 40-character SHA listed in `action-shas.txt`; local and `docker://` refs exempt; `with:` keys still valid for each action (actionlint stops checking inputs of SHA-pinned actions) |
| Intermediate | Extract a composite action (`cicd-composite-action`) | L9 | lab | lint clean; valid composite metadata; `shell` on every `run` step; an optional `python-version` input defaulting to `3.12` and used; all three jobs call the action after checkout, with the duplicated steps gone |
| Intermediate | Turn the CI job into a reusable workflow with inputs (`cicd-reusable-inputs`) | L10 | lab | lint clean (with the caller checks running); the callee declares `python-version` (string, required) and `run-lint` (boolean, default `true`) and uses both; the caller calls `./.github/workflows/python-ci.yml` with `python-version` and has no `runs-on` or `steps`; the test steps are gone from the caller |
| Senior | Make the fork-PR workflow safe (`cicd-safe-pr-target`) | L7 | break-and-fix | lint clean; PR code runs only under `pull_request` with no `write`; nothing under `pull_request_target` or `workflow_run` checks out the PR head; the commenting workflow has `pull-requests: write` (plus `actions: read` for the cross-run download) and no other `write`; no untrusted value inline in `run:` |
| Senior | Deploy to AWS with OIDC behind an environment (`cicd-oidc-deploy`) | L8 | lab | lint clean; no static AWS keys; `id-token: write` on `deploy` only; `configure-aws-credentials` with `role-to-assume` and `aws-region`; `deploy` uses `production`, needs `test` and runs only on `main`; the trust policy pins `aud` and the exact environment `sub` (name-based or ID-based form) with `StringEquals` |
| Senior | Secrets into a reusable workflow: `inherit` vs explicit (`cicd-reusable-secrets`) | L11 | break-and-fix | lint clean; no `secrets: inherit`; the callee declares the required registry-token secret and a registry input; the caller passes exactly those; the callee no longer reads the caller's `env`; the calling job's permissions are exactly `contents: read` and `packages: write` |
| Senior | Get the image tag back from a reusable workflow (`cicd-reusable-outputs`) | L12 | lab | lint clean; the callee job exposes `tag`; `on.workflow_call.outputs.image-tag` maps to it; `deploy` needs `build` and reads `needs.build.outputs.image-tag` |

Content notes for the Lab author:
- L11: name the secret `registry_token`, not `registry-token`. The docs give no naming rule for `workflow_call` secret ids (research Part 3, L11).
- L8: the Lab text says it assumes the name-based `sub` format; the check accepts the ID-based form too (research Part 3, L8).

Interview Questions: all 30 from research Part 2 (8 Beginner, 11 Intermediate, 11 Senior). The Key points and sources are there; Model answers are still to be written. Ids are chosen when written, start with `cicd-`, and must not equal a Lab id. Links to Labs (`fromLab`, with the file chosen when the question is written):

| Research question | Linked Lab |
|---|---|
| B1 (CI on a pull request) | `cicd-first-workflow` |
| B3 (backend-only triggers) | `cicd-fix-triggers` |
| B5 (test matrix) | `cicd-matrix` |
| B7 (lock down the token) | `cicd-least-privilege` |
| I1 (45-minute CI), I4 (stale runs and colliding deploys) | `cicd-speed-up-ci` |
| I7 (composite action or reusable workflow) | `cicd-composite-action` |
| I9 (replace IAM user keys), S6 (any workflow can assume any role) | `cicd-oidc-deploy` |
| I10 (environment secret not visible) | `cicd-reusable-secrets` |
| S1 (standardise 50 services), S2 (renamed input broke callers) | `cicd-reusable-inputs` |
| S4 (fork PRs need a write token) | `cicd-safe-pr-target` |
| S5 (compromised third-party action) | `cicd-pin-actions` |
| the other 16 | standalone |

### Build order (thin vertical slices, each working in the browser before the next)
0. **Sandbox image and grader library:** the Dockerfile, `cicd.py` with its unit tests run at build, `cicd` in `OWN_IMAGE`, and the sandbox folder in the content hash. Proof: in a CI/CD sandbox's terminal, `actionlint -version` and `python3 -c 'import yaml'` work.
1. **One Lab end to end:** the Example App and `cicd-first-workflow`, passing self-test, checked in the browser.
2. **The cross-file Lab:** `cicd-reusable-inputs`, passing self-test. This proves the `.git` handling in `lint()`, where the problem hid in research.
3. **Editor:** actionlint in the app image, `files` on `/api/validate`, revalidation on `action.yml` edits, and the two SchemaStore schemas in `monaco-yaml`.
4. **Content, one Level at a time:** the remaining 10 Labs passing self-test, then that Level's Interview Questions.

### Track done when
- All 12 Labs are verified and all 30 Interview Questions pass the structural check.
- With the app and sandbox images built, the whole Track works with the network off.
- The Learner has passed the Beginner Level and answered one Interview Question at each Level on the real app.

## Testing Decisions

- Same seams as the MVP: the HTTP and WebSocket API against a real Docker engine with Sysbox, and the self-test CLI.
- Seam 1 adds validation tests through `/api/validate`:
  - a workflow with an expression error gets a `Result` with its line;
  - a caller that omits a required input of a local callee gets the finding only when the callee is sent in `files`, and none without it, so a regression in the temp-folder setup shows up;
  - a caller of a local composite action with an undefined input gets the finding on the `with:` key line of that input (actionlint reports it there; broken action metadata goes on the `uses:` line);
  - messages contain repo paths, never the temporary folder;
  - an `action.yml` path on its own returns no findings.
- Seam 2: running self-test over the CI/CD Track is the test that the content and the grader work. A fixture Lab must go stale when only the Track's sandbox folder changes.
- The grader helpers are tested by `test_cicd.py` at image build. They cover at least: `on` loaded as `True`; `glob_match` with `*`, `**` and `!`; `expand_matrix` with `exclude` partial matches and an `include` that becomes a new combination; `job_permissions` with workflow-level, job-level, `read-all`, `write-all` and `{}`; and `lint` reporting a missing required input of a local callee from a folder with no `.git` of its own.

## Out of Scope

- Running workflows: nektos/act, GitHub-hosted or self-hosted runners, and any GitHub access. act may come back later as an optional criterion for L12 only, after it is measured inside the 1 GB sandbox.
- GitLab CI, Jenkins, CircleCI and other CI systems.
- Labs on organization rulesets and required workflows, Dependabot, workflow dependency lockfiles, self-hosted runner security, and deployment strategies (blue-green, canary, rollback). These stay as Interview Questions.
- OIDC to Azure or Google Cloud in Labs.
- shellcheck and pyflakes while typing, and JSON schema validation in checks.

## Decided Questions

Chosen by the Learner on 2026-12-14:

1. **One shared grader, not a copy per Lab.** Checks run inside the sandbox under the MVP's check contract, so "shared grader code in the backend" is realised as a library in the Track's sandbox image, built and hashed like the Terraform image. The backend still never grades.
2. **act is out of the first version.** Every Lab is graded by actionlint plus structural criteria.
3. **First Labs:** `cicd-first-workflow`, then `cicd-reusable-inputs`.

## Further Notes

- Still **[unverified]**, to settle while building:
  - that `py3-yaml` and `git` install cleanly on the `docker:dind` image's Alpine 3.25;
  - the exact time actionlint takes inside the 1 GB sandbox (about 3 ms for two files on the host);
  - that the editor's extra request payload (all editor files) stays small enough not to matter; CI/CD Labs have at most three editor files.
- Research gaps that affect content: the act support matrix page now returns 404, and the claim that a job-level `permissions` block replaces the workflow-level one is not stated verbatim in the docs. Neither changes this spec.
- I6's "Asked in" source is a GitHub feature request (discussion 44490), not an interview page. Say so when that question is written.
