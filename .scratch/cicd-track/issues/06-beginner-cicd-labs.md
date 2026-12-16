# 06: Beginner CI/CD Labs

**What to build:** The Learner can do the rest of the Beginner Labs from the syllabus, each verified by self-test.

Source: [the CI/CD Track spec](../spec.md), syllabus; research Part 3, L2 and L3.

**Blocked by:** 03

**Status:** ready-for-agent

- [ ] The grader library gains `glob_match` (GitHub filter-pattern rules: `*` does not match `/`, `**` matches anything including `/`, `!` patterns by order) and `expand_matrix` (product, then `exclude` by partial match, then `include`), with unit tests at image build. Python's `fnmatch` is not used
- [ ] `cicd-fix-triggers` (break-and-fix): `lint` clean; no event mixes `branches` with `branches-ignore` or `paths` with `paths-ignore`; `app/**` and the workflow file trigger CI on both events while `docs/readme.md` does not, and `app/sub/x.py` is judged by GitHub's rules; exactly one weekly schedule
- [ ] `cicd-matrix` (lab): `lint` clean; the matrix expands to the 5 expected combinations; `fail-fast: false`; the experimental combination may fail without failing the run; the setup step uses the matrix value
- [ ] Each has instructions, ordered hints, a Solution folder and `solution.md`, and passes self-test with its `selftest.json`
