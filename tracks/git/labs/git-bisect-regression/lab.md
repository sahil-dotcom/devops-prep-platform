# Find the commit that broke the test

`/lab` is the `pricing` service. `tax.sh` adds 20% VAT to an amount, and `test.sh` checks it: `sh tax.sh 100` must print `120`.

The test passed on the tag **`v1.0`**. It fails on `main`, 64 commits later. Every one of those commits retunes the same two numbers in `tax.sh`, so reading the diffs is slow. A few commits in the middle do not even build: on those, `test.sh` exits `125`.

Find the **first bad commit**, so that:

- its full hash (or a unique abbreviation) is on the first line of `answer.txt`, which is open in the editor
- no bisect is still in progress, and you are back on `main`
- `main` and the working tree are unchanged

Useful commands: `sh test.sh`, `git bisect start`, `git bisect good`, `git bisect bad`, `git bisect skip`, `git bisect run`, `git bisect log`, `git bisect reset`.
