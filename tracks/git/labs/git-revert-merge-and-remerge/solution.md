```sh
# 1. Back the feature out, without rewriting main
git log --oneline --graph main                 # the merge is 5e0f6a9
git revert -m 1 5e0f6a9                        # undo it relative to parent 1, main's side
git push origin main

# 2. Land the whole feature, with the fix
git revert <the revert commit>                 # "revert the revert": the original code comes back
git merge feature/checkout                     # now brings only "Handle empty carts", cleanly
git push origin main
```

- **`-m 1` picks the mainline.** A merge has two parents, so "undo this commit" is ambiguous until you say which side to keep. Parent 1 is the branch that was merged into, here `main`.
- **A reverted merge is still a merge.** `git revert -m 1` undoes the merge's *changes*, but not the *history*: Git still sees the feature's three commits as part of `main`. Merging `feature/checkout` again therefore brings only the commits made since. Here that conflicts (the fix edits `checkout.py`, which `main` no longer has), and even without a conflict the original code would stay missing. This is the case described in Git's *How to revert a faulty merge* document.
- **Revert the revert, then merge.** That restores the original code as a new commit, and the merge adds the fix on top. A different route is to rebase the feature onto `main` with new hashes, so Git no longer sees it as merged. That suits a branch nobody else shares.
- **Never `reset --hard` and force-push `main`.** Everyone has pulled, and a deploy pipeline may have recorded those hashes.
- A real team would also add a test for the empty cart with the fix, so the second merge is safer than the first.
