# 04: Reusable workflow Lab with inputs

**What to build:** The Learner can do `cicd-reusable-inputs`: move a CI job into a reusable workflow with typed inputs and call it from the original workflow. Its check proves that the grader's `lint` catches caller and callee mismatches across files.

Source: [the CI/CD Track spec](../spec.md), syllabus (`cicd-reusable-inputs`); research Part 3, L10, and Part 4 (a) on the `.git` folder.

**Blocked by:** 03

**Status:** done

- [x] `cicd-reusable-inputs` (lab, Intermediate), with a caller file and a callee file as editor files
- [x] Criteria: `lint` clean; the callee declares `python-version` (string, required) and `run-lint` (boolean, default `true`) and uses both; the caller calls the local callee with `python-version` and has no `runs-on` or `steps`; the test steps are gone from the caller
- [x] A caller that omits the required input fails `lint` with actionlint's `[workflow-call]` message, even if the Learner deleted `/lab/.git`
- [x] Instructions, ordered hints, a Solution folder and `solution.md`; passes self-test with its `selftest.json`

## Comments

- Criteria ids: `lint`, `callee-inputs`, `callee-uses-inputs`, `caller-calls`, `no-duplicate`. `no-duplicate` also requires the unit tests to run in `python-ci.yml`, so moving the job means moving it, not deleting it.
- The `run-lint` step is a stdlib syntax check (`python -m compileall -q app`) rather than pyflakes, so the Learner can run it offline in the terminal.
- No grader change was needed: `lint()` from ticket 03 already supplies the empty `.git`. Checked against variants in the sandbox image: a caller with no `with:` and `/lab/.git` deleted fails `lint` with `input "python-version" is required by "./.github/workflows/python-ci.yml" reusable workflow`.
- Self-test step 6 linted each Solution file alone, so a caller warned "could not read reusable workflow file". It now passes the Solution's other files to `validate`, as the spec says (workflows linted as a set); covered in `server/selftest.test.ts` with caller/callee files in the `st-cicd` fixture.
