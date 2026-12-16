# Add a test matrix

`/lab` is the Example App's repo. Its CI in `.github/workflows/ci.yml` runs the unit tests on Python 3.12 on Linux only. Add a matrix to the `test` job so that it runs the tests:

- on Python 3.11, 3.12 and 3.13 on `ubuntu-latest`
- on Python 3.13 only on `windows-latest`
- on Python 3.14 on `ubuntu-latest` as **experimental**: it may fail without failing the run

and one failing version must not cancel the others.

The check reads your workflow and never runs it. It passes when:

- actionlint reports no problems
- the matrix expands to exactly those 5 combinations of `runs-on` and `python-version`
- `strategy.fail-fast` is `false`
- the job's `continue-on-error` is true for the 3.14 combination only, written as `${{ matrix.<key> }}` or `${{ matrix.<key> == <value> }}`
- the `actions/setup-python` step takes its `python-version` from the matrix

Try `actionlint` in the terminal, then press **Check**.
