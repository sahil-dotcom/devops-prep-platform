#!/bin/sh
# Reads the repository in /lab. Every run prints the same five ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh's fixed dates: main's tip, and the tree of main merged with the branch (main's changes plus the feature's final code).
MAIN=adace105c33bfde4f1898f0a0f0f2a99c16a25d4 TREE=bd485185668280a69dc4d97ad4fcc96d0008ecca
B=refs/heads/feature/rate-limit
T_BASE="feature/rate-limit sits on the current main, and main is unchanged" T_TWO="Exactly two commits, no merges" T_CODE="The final code is unchanged"
T_MSG="The messages are Add rate limiter, then Add rate limiter tests" T_SPLIT="The first commit changes only src/, the second only tests/"
cd /lab
if [ "$(git rev-parse -q --verify main)" != $MAIN ]; then r on-main "$T_BASE" false "main moved to $(git rev-parse --short main): leave main as it was (git branch -f main $MAIN)"
elif git merge-base --is-ancestor main $B 2>/dev/null; then r on-main "$T_BASE" true
else r on-main "$T_BASE" false "main is not an ancestor of feature/rate-limit: rebase it onto main"
fi

count=$(git rev-list --count main..$B 2>/dev/null || echo 0) merges=$(git rev-list --merges main..$B 2>/dev/null | wc -l)
if [ "$merges" -gt 0 ]; then r two-commits "$T_TWO" false "the branch has $merges merge commits: rebase instead of merging main"
elif [ "$count" = 2 ]; then r two-commits "$T_TWO" true
else r two-commits "$T_TWO" false "main..feature/rate-limit has $count commits, want 2"
fi

if [ "$(git rev-parse -q --verify "$B^{tree}")" = $TREE ]; then r same-code "$T_CODE" true
else r same-code "$T_CODE" false "the branch's final tree differs: git diff $TREE feature/rate-limit shows how"
fi

subjects=$(git log --reverse --format=%s main..$B 2>/dev/null | tr '\n' '|')
if [ "$subjects" = "Add rate limiter|Add rate limiter tests|" ]; then r messages "$T_MSG" true
else r messages "$T_MSG" false "the subjects are: $subjects"
fi

first=$(git diff --name-only main $B~1 2>/dev/null | tr '\n' ' ') second=$(git diff --name-only $B~1 $B 2>/dev/null | tr '\n' ' ')
if [ "$count" != 2 ]; then r split-right "$T_SPLIT" false "not checked: the branch does not have two commits"
elif [ "$first" = "src/limiter.py " ] && [ "$second" = "tests/test_limiter.py " ]; then r split-right "$T_SPLIT" true
else r split-right "$T_SPLIT" false "the first commit changes: $first; the second: $second"
fi
exit 0
