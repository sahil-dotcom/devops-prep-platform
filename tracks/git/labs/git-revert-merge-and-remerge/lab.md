# Back out a bad merge, then land the fixed feature

`/lab` is the `storefront` service, cloned from `origin` (`/srv/origin.git`). Yesterday `feature/checkout` (three commits that add `checkout.py` and `cart.py`) was merged into `main` with a merge commit and deployed. It broke checkout for every customer with an empty cart. Two unrelated commits have landed on `main` since, and everyone has pulled.

Two things, in order:

1. **Now:** back the feature out of `main` without rewriting history, and push, so production can deploy without it.
2. **Then:** the team has pushed one fix commit to `feature/checkout` ("Handle empty carts"). Land the **whole** feature again, the original three commits' code plus the fix, on `main`, and push.

When you are done:

- `origin`'s `main` still contains every commit it had before
- `main`'s history has a commit that reverted the merge
- the fix commit is in `main`'s history
- `main`'s `checkout.py` and `cart.py` are exactly what `feature/checkout` has now
- your `main` and `origin`'s `main` are the same commit

Useful commands: `git log --oneline --graph`, `git show`, `git revert -m`, `git merge`, `git diff`, `git push`.
