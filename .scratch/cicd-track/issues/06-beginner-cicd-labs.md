# 06: Beginner CI/CD Labs

**What to build:** The Learner can do the rest of the Beginner Labs from the syllabus, each verified by self-test.

Source: [the CI/CD Track spec](../spec.md), syllabus; research Part 3, L2 and L3.

**Blocked by:** 03

**Status:** done

- [x] The grader library gains `glob_match` (GitHub filter-pattern rules: `*` does not match `/`, `**` matches anything including `/`, `!` patterns by order) and `expand_matrix` (product, then `exclude` by partial match, then `include`), with unit tests at image build. Python's `fnmatch` is not used
- [x] `cicd-fix-triggers` (break-and-fix): `lint` clean; no event mixes `branches` with `branches-ignore` or `paths` with `paths-ignore`; `app/**` and the workflow file trigger CI on both events while `docs/readme.md` does not, and `app/sub/x.py` is judged by GitHub's rules; exactly one weekly schedule
- [x] `cicd-matrix` (lab): `lint` clean; the matrix expands to the 5 expected combinations; `fail-fast: false`; the experimental combination may fail without failing the run; the setup step uses the matrix value
- [x] Each has instructions, ordered hints, a Solution folder and `solution.md`, and passes self-test with its `selftest.json`

## Comments

- 2026-12-16, built on branch cicd-06. `glob_match(patterns, path)` takes one pattern or a list; in a list the last matching pattern decides (`!` excludes, a later positive pattern re-includes). Besides `*` and `**` it handles `**/` (also matching nothing, so `**/README.md` covers the root), `?` and `+` (quantifying the preceding character), `[...]` and `\` escapes. `expand_matrix(strategy)` follows the worked example in GitHub's "Expanding or adding matrix configurations" (its test), and a matrix of only `include` runs each entry.
- `cicd-matrix` evaluates the job's `continue-on-error` per combination, but only a literal, `${{ matrix.k }}` or `${{ matrix.k ==/!= literal }}` (a `shortcut:` comment in check.sh); the Lab text names those forms. Combinations are compared as rendered `runs-on` and `python-version`, so matrix key names are free.
- `cicd-first-workflow`'s `triggers` now uses `glob_match`, replacing its `shortcut:` (exact name, `*` or `**`).
