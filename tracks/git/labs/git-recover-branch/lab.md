# Bring back a deleted branch with its original commits

`/lab` is the `invoicing` service, cloned from `origin` (`/srv/origin.git`). A teammate tidied up branches before lunch and ran:

```sh
git branch -D feature/billing
git push origin --delete feature/billing
```

`feature/billing` held three commits that were never merged: two days of work on invoice PDFs. They then made a commit on `main`, so `HEAD@{1}` is not the answer.

Restore the branch, with the **original** commits (the same hashes, not a re-creation), so that:

- `feature/billing` exists locally at its old tip
- `feature/billing` exists on `origin` at that same commit
- your local `feature/billing` tracks `origin/feature/billing`

Useful commands: `git reflog`, `git log -g --oneline`, `git show`, `git branch`, `git push -u`.
