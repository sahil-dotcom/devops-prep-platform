```sh
git bisect start main v1.0        # bad, then good
git bisect run sh test.sh         # 0 good, 125 skip, 1-127 bad
# ... 9067851... is the first bad commit
git bisect reset
```

The first bad commit is **"Retune the VAT split (revision 37)"**, where `base + adj` became 21.

- **Bisect is a binary search.** 64 commits take about 6 tests instead of 64. Each answer halves the range between the newest good and the oldest bad commit.
- **`git bisect skip`** (or exit code `125` from the script) handles commits that cannot be tested, such as the broken builds at revisions 20, 45 and 50. If a skipped commit sits right next to the culprit, bisect lists all the candidates instead of one.
- **`git bisect run`** automates it with any script whose exit code means good or bad. In real work, that is the failing test or a `curl` against a build. Keep the script outside the tree, or make sure it is the same at every commit.
- `git bisect log` records the session, and `git bisect replay` re-runs it. `git bisect reset` goes back to where you started. Until then, `HEAD` is detached on whatever commit bisect checked out last.
- `git log -S` or `-G` finds commits that change a string. Here every commit changes the same lines, so searching does not narrow it down and bisect does.
