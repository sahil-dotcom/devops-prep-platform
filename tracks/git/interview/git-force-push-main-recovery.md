---
id: git-force-push-main-recovery
track: git
level: senior
title: "Someone force-pushed an old `main` over the remote, wiping 12 commits. Restore it."
---
A junior engineer force-pushed an old local `main` over `origin/main`, wiping 12 commits from four people. Branch protection was off. Since then, one more person has pushed a commit on top. Restore `main` without losing anything, and make sure it cannot happen again.

## Key points
- The lost commits still exist in other clones: anyone who fetched before the push has the old tip in the reflog of `refs/remotes/origin/main`, and their fetch printed "forced update" with both hashes.
- On the server, the old objects usually stay until garbage collection; a self-hosted bare repository has a reflog only if `core.logAllRefUpdates` is on (off by default for bare repositories).
- Rebuild: put the commits pushed after the accident on top of the recovered tip, check with `git merge-base --is-ancestor <old-tip> <candidate>`, then push with `--force-with-lease=main:<current-bad-tip>`.
- Freeze pushes to `main` while repairing, and tell people not to "fix" it by force-pushing their own copies.
- Prevention: branch protection, or `receive.denyNonFastForwards` and an `update` or `pre-receive` hook that rejects non-fast-forward updates to `main`.
- Teach `--force-with-lease --force-if-includes` for the branches where force pushes are legitimate.

## Model answer
First I stop the bleeding: announce a freeze on `main`, and ask everyone not to push, and above all not to force-push their own copy "to fix it". Then I find the last good tip. Any clone that fetched before the accident has it. The fetch afterwards printed `+ <old>...<new> main -> origin/main (forced update)`, and `git reflog show origin/main` lists the previous value. CI systems that built `main` also recorded the hash. On a self-hosted server, the old objects are normally still in the repository until gc. A bare repository keeps a reflog only if `core.logAllRefUpdates` was enabled.

Next I rebuild. In a clone with the old tip, I create `fix-main` at it and bring in what was pushed after the accident: cherry-pick or rebase the one new commit on top, if it was built on the old, stale `main`, and check whether the old local `main` had commits of its own that are not in the good tip. `git merge-base --is-ancestor <old-tip> fix-main` must succeed for the old tip, and for every commit pushed since. Then `git push --force-with-lease=main:<current-bad-tip> origin fix-main:main`. The explicit lease means the push fails if anyone pushed in the meantime, so the repair cannot cause a second accident. Everyone then fetches. People whose `main` was reset by a pull run `git reset --hard origin/main`, after checking they have no local commits.

Then prevention, so it is not a training issue alone. Turn on branch protection on the hosting service, with no force pushes and no deletes on `main`. On a self-hosted server, set `receive.denyNonFastForwards`, or use an `update` hook that rejects non-fast-forward updates to protected refs. For branches where force-pushing is normal, the team uses `--force-with-lease --force-if-includes`.

## Follow-ups
### How does an `update` hook tell that a push is a non-fast-forward?
It receives the ref name and the old and new hashes. If `git merge-base --is-ancestor <old> <new>` fails, the update would drop commits, so the hook exits non-zero and the push is rejected.

### Nobody has a clone that fetched before the accident. What then?
Ask the hosting service. Many keep a ref history or an event log, and the objects often remain until their gc. The four authors also still have their own commits locally.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q9) ; https://www.git-tower.com/learn/git/faq/git-interview-questions
- https://git-scm.com/docs/git-reflog#_description
- https://git-scm.com/docs/git-fetch#_output
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-corelogAllRefUpdates
- https://git-scm.com/docs/git-gc#_description
- https://git-scm.com/docs/git-merge-base#_options
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-receivedenyNonFastForwards
- https://git-scm.com/docs/githooks#update
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes
