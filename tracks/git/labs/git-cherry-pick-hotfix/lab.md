# Backport one fix to a release branch

`/lab` is the `refunds` service, cloned from `origin` (`/srv/origin.git`). Production runs `release/2.4`, which was cut from `main` 30 commits ago. Since then `main` gained new features, and one bug fix: **"Fix null deref in refund handler"**. Refunds with no line items crash production, and that fix must ship today, alone.

Put that one fix on `release/2.4` and push it, so that:

- `release/2.4` on `origin` has exactly **one** new commit
- that commit makes the same change as the fix on `main`
- its message records which commit it was copied from
- none of `main`'s other changes reach `release/2.4`

Useful commands: `git log --oneline --grep`, `git show --stat`, `git switch`, `git cherry-pick`, `git push`.
