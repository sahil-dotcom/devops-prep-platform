# Remove a leaked key from all history

`/lab` is the `ledger` service, cloned from `origin` (`/srv/origin.git`). Months ago someone committed an AWS secret access key to `config/settings.yaml`. A later commit replaced it with `${AWS_SECRET}`, but the key is still in the history of `main`, of `release/1.0`, and of the annotated tag `v1.0`. Security has **already rotated the key**. Your job is to make sure the next person to clone does not find it.

The key starts with `wJalrXUtnFEMI`.

Rewrite the history so that:

- the key is in **no object at all**, reachable or not, in your clone and in `origin`
- everything else stays: `main` still has 40 commits with the same messages, `release/1.0` still has 30, `v1.0` is still an annotated tag on the same release commit, and `main`'s final files are unchanged
- `origin`'s `main` is the rewritten history, and your `main` matches it

At work you would use `git filter-repo`, which Git's own documentation recommends over `git filter-branch`. It is a Python tool, and this sandbox has no Python, so use `git filter-branch`, which ships with Git. The check looks only at the result, so any tool that gets there passes.

Useful commands: `git log --all -S`, `git filter-branch`, `git for-each-ref`, `git reflog expire`, `git gc`, `git push --force`, `git cat-file --batch-all-objects --batch-check`.
