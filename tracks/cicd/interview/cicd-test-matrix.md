---
id: cicd-test-matrix
track: cicd
level: beginner
title: Run the tests on several language versions and operating systems
fromLab: cicd-matrix
file: .github/workflows/ci.yml
---
Here is the matrix workflow you wrote. The tests must run on three language versions and two operating systems, a few combinations are not needed, and one new version is experimental. Walk me through how the matrix does that.

## Key points
- `strategy.matrix` creates one job per combination, at most 256 per run.
- `exclude` matches partially; `include` is processed after `exclude` and can add new combinations or extra keys.
- `fail-fast` defaults to `true` and cancels the rest of the matrix on the first failure.
- `max-parallel` caps how many matrix jobs run at once.
- `continue-on-error: ${{ matrix.experimental }}` lets one combination fail without failing the run.

## Model answer
`strategy.matrix` with `os: [ubuntu-latest, windows-latest]` and `python: ["3.11", "3.12", "3.13"]` gives the product, six jobs, each with its own `matrix.os` and `matrix.python`. `runs-on: ${{ matrix.os }}` and `python-version: ${{ matrix.python }}` use them. The versions are quoted, because YAML reads `3.10` as the number 3.1.

We only support the newest Python on Windows, so `exclude` drops `windows-latest` with 3.11 and with 3.12. An exclude entry matches partially: an entry with only `os: windows-latest` would remove all three Windows jobs. That leaves four.

`include` runs after `exclude`. My entry `{os: ubuntu-latest, python: "3.14", experimental: true}` cannot be added to any existing combination without overwriting a value, so it becomes a fifth job of its own. An include entry that only adds a new key, such as `experimental`, is merged into every combination it matches instead.

By default `fail-fast: true` cancels the rest of the matrix as soon as one job fails, which hides whether the others would have passed, so I set `fail-fast: false`. `continue-on-error: ${{ matrix.experimental == true }}` on the job lets the 3.14 job fail without failing the run, while every supported combination still must pass. If runners were scarce I would add `max-parallel`. A matrix can produce at most 256 jobs per run.

## Follow-ups
### You added `include: [{node: 24}]` and got one extra job, not six. Why?
An include entry that cannot be added to an original combination without overwriting a value becomes a new combination of its own. To add Node 24 for every OS, add it to the `node` list instead.

### The matrix has 300 combinations. What happens?
A matrix may generate at most 256 jobs per run, so the workflow fails. Split it, or generate a smaller matrix from a previous job's output with `fromJSON`.

## Sources
- Asked in: https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategymatrix
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategymatrixexclude
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/run-job-variations#expanding-or-adding-matrix-configurations
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategyfail-fast
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategymax-parallel
- https://docs.github.com/en/actions/reference/limits
