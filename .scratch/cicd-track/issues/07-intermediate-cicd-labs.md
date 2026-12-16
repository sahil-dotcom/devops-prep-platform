# 07: Intermediate CI/CD Labs

**What to build:** The Learner can do the rest of the Intermediate Labs from the syllabus, each verified by self-test.

Source: [the CI/CD Track spec](../spec.md), syllabus; research Part 3, L4, L5, L6 and L9.

**Blocked by:** 03

**Status:** ready-for-agent

- [ ] The grader library gains `job_permissions` (a job's resolved permissions: a job block applies instead of the workflow block, unlisted scopes become `none`, `read-all`, `write-all` and `{}` expand) and `uses_refs` (every step and job `uses:` with its location), with unit tests at image build
- [ ] `cicd-least-privilege` (break-and-fix): `lint` clean; no `write-all`; each job's resolved permissions grant exactly what it needs and no other `write`
- [ ] `cicd-speed-up-ci` (lab): `lint` clean; a concurrency group per workflow and ref with a fallback; cancellation only for pull requests; a cache key from `hashFiles` of `requirements.txt` and `runner.os`, or `setup-python` with `cache: pip`; a prefix restore key when `actions/cache` is used
- [ ] `cicd-pin-actions` (break-and-fix): `lint` clean; every remote `uses:` pinned to a 40-character SHA that `action-shas.txt` lists for that action; local and `docker://` refs exempt; `with:` keys checked against a small allow-list per action, because actionlint stops checking inputs of SHA-pinned actions
- [ ] `cicd-composite-action` (lab): `lint` clean; valid composite metadata (`name`, `description`, `runs.using: composite`); `shell` on every `run` step; an optional `python-version` input defaulting to `3.12` and used; all three jobs call the action after checkout, with the duplicated steps gone
- [ ] Each has instructions, ordered hints, a Solution folder and `solution.md`, and passes self-test with its `selftest.json`
