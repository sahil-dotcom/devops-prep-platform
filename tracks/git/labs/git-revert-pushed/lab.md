# Undo a pushed commit without rewriting history

`/lab` is the `checkout-api` service, cloned from `origin` (the bare repository `/srv/origin.git`). An hour ago the commit **"Bump upstream timeout to 1s"** went out on `main`. Since then the payment provider's requests pile up and time out. Two more commits have landed on top of it, and the whole team has pulled `main`.

Undo that one commit, keeping the two commits after it, in a way that does not break anyone's clone, and push the result to `origin`. When you are done:

- `origin`'s `main` still contains every commit it had before
- a new commit on `main` undoes exactly what "Bump upstream timeout to 1s" changed
- your `main` and `origin`'s `main` are the same commit

Useful commands: `git log --oneline`, `git show`, `git revert`, `git push`, `git log origin/main`.
