---
id: git-bisect-ci-failure
track: git
level: intermediate
title: "CI on `main` went red somewhere in the last 200 commits. Find the commit fast."
fromLab: git-bisect-regression
---
An integration test on `main` fails. It passed on the release tag `v3.1.0`, 200 commits ago, and nobody knows which commit broke it. Some commits in between do not build at all. How do you find the culprit quickly?

## Key points
- `git bisect start <bad> <good>` binary-searches the range: about log2(200), so 8 tests instead of 200.
- `git bisect run ./ci-test.sh` automates it: exit 0 is good, 1 to 127 (except 125) is bad.
- Exit 125, or `git bisect skip`, marks a commit that cannot be tested, such as an unrelated broken build.
- `--first-parent` follows only `main`'s merges, which finds the PR rather than a commit inside it.
- `git bisect log` records the session; `git bisect reset` returns to where you started.

## Model answer
`git bisect` does a binary search over history. `git bisect start main v3.1.0` marks `main` bad and the tag good, and Git checks out a commit halfway between. I run the test and answer `git bisect good` or `git bisect bad`. Each answer halves the range, so 200 commits take about 8 tests. At the end Git prints the first bad commit.

Doing that by hand is slow, so I write a small script that builds and runs just the failing test, and use `git bisect run ./ci-test.sh`. Exit 0 means good, 1 to 127 means bad, and 125 means "cannot test this one". The commits that do not build need 125: the script exits 125 when the build fails, and bisect skips them. If a skipped commit is right next to the culprit, bisect reports all the candidates instead of one. The script must be the same at every commit, so I keep it outside the work tree or copy it to `/tmp` first.

On a `main` where every change comes in through a merge, `git bisect start --first-parent` only walks the merge commits. That points to the pull request that broke the build, which is often the useful answer, and I can then bisect inside that branch. `git bisect log` saves the session to share or replay, and `git bisect reset` puts me back on the branch I started from.

## Follow-ups
### Why do squash merges or broken intermediate commits make bisect worse?
Bisect can only blame a whole commit. A large squash merge gives a coarse answer, and commits that do not build force skips that blur the result. Small commits that each build make bisect precise.

### The failure is flaky. What changes?
A single run cannot decide good or bad. The script should run the test several times and report bad only on a real failure, or the search goes the wrong way and blames an innocent commit.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q8) ; https://hackr.io/blog/git-interview-questions (Q41) ; https://www.geeksforgeeks.org/git/git-interview-questions-and-answers/ (Q71)
- https://git-scm.com/docs/git-bisect#_description
- https://git-scm.com/docs/git-bisect#_bisect_run
- https://git-scm.com/docs/git-bisect#_bisect_skip
- https://git-scm.com/docs/git-bisect#_options
- https://git-scm.com/docs/git-bisect#_bisect_log_and_bisect_replay
- https://git-scm.com/docs/git-bisect#_bisect_reset
