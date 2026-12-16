# 04: Reusable workflow Lab with inputs

**What to build:** The Learner can do `cicd-reusable-inputs`: move a CI job into a reusable workflow with typed inputs and call it from the original workflow. Its check proves that the grader's `lint` catches caller and callee mismatches across files.

Source: [the CI/CD Track spec](../spec.md), syllabus (`cicd-reusable-inputs`); research Part 3, L10, and Part 4 (a) on the `.git` folder.

**Blocked by:** 03

**Status:** ready-for-agent

- [ ] `cicd-reusable-inputs` (lab, Intermediate), with a caller file and a callee file as editor files
- [ ] Criteria: `lint` clean; the callee declares `python-version` (string, required) and `run-lint` (boolean, default `true`) and uses both; the caller calls the local callee with `python-version` and has no `runs-on` or `steps`; the test steps are gone from the caller
- [ ] A caller that omits the required input fails `lint` with actionlint's `[workflow-call]` message, even if the Learner deleted `/lab/.git`
- [ ] Instructions, ordered hints, a Solution folder and `solution.md`; passes self-test with its `selftest.json`
