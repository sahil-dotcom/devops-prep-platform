`strategy.matrix` lists values per key, and GitHub runs one job per combination: `os` times `python` makes 6. GitHub then applies the two lists in a fixed order:

1. **`exclude`** removes every combination an entry matches, even partly. `{os: windows-latest, python: "3.11"}` removes one job; an entry with only `os: windows-latest` would remove all three Windows jobs.
2. **`include`** merges each entry into every combination whose original values it does not change, and adds it as a new combination when it fits none. `python: "3.14"` is not one of the original `python` values, so the entry becomes a job of its own, carrying `experimental: true`. An entry with only `experimental: false` would instead be added to every job.

That leaves 3 Linux jobs, 1 Windows job and the experimental one: 5.

`runs-on: ${{ matrix.os }}` and `python-version: ${{ matrix.python }}` read the combination's values. Quote versions: YAML reads `3.10` as the number `3.1`.

`fail-fast: false` keeps the other jobs running when one fails; the default `true` cancels them, so one broken version hides the results of the rest. `continue-on-error` on the job, true only where `matrix.experimental` is, lets the 3.14 job fail while the run still passes. The other combinations have no `experimental` key, which compares as not equal to `true`.
