#!/bin/sh
# Reads /lab and the bare origin /srv/origin.git. Every run prints the same five ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh's fixed dates: main's tip as pushed, the bad merge, and the fix on feature/checkout.
OLD=cc521421a6c4e18059034e939b0fddcf89aea5f5 MERGE=5e0f6a98ef6de2b7d137f4b3fd606b166f6c2147 FIX=46ca1ac86717e9bef0c4448c59e82ad049c1335c
T_KEEP="origin's main still has every commit it had" T_REV="main's history has a commit that reverted the merge" T_FIX="The fix commit is in main's history"
T_FULL="main's checkout.py and cart.py match feature/checkout" T_PUSH="Your main and origin's main are the same commit"
O="git -C /srv/origin.git"
pid() { git patch-id --stable | cut -d' ' -f1; }

if $O merge-base --is-ancestor $OLD main 2>/dev/null; then r no-rewrite "$T_KEEP" true
else r no-rewrite "$T_KEEP" false "origin's main no longer contains $OLD: history was rewritten"
fi

# A revert of the merge relative to its first parent has the patch of the diff from the merge back to main's side.
want=$(git -C /lab diff $MERGE $MERGE^1 | pid) found=
for c in $($O rev-list --no-merges $OLD..main 2>/dev/null); do [ "$($O diff $c^ $c | pid)" = "$want" ] && found=$c && break; done
if [ -n "$found" ]; then r reverted "$T_REV" true
else r reverted "$T_REV" false "no commit after $(git rev-parse --short $OLD) on origin's main undoes the merge: git revert -m 1 $(git rev-parse --short $MERGE)"
fi

if $O merge-base --is-ancestor $FIX main 2>/dev/null; then r fix-merged "$T_FIX" true
else r fix-merged "$T_FIX" false "origin's main does not contain Handle empty carts ($(git rev-parse --short $FIX)): merge feature/checkout"
fi

bad=
for f in checkout.py cart.py; do [ "$($O rev-parse -q --verify main:$f)" = "$($O rev-parse $FIX:$f)" ] || bad="$bad $f"; done
if [ -z "$bad" ]; then r feature-complete "$T_FULL" true
else r feature-complete "$T_FULL" false "these differ from feature/checkout (or are missing) on origin's main:$bad. Merging again after a revert brings only the new commits: revert the revert first"
fi

if [ "$(git -C /lab rev-parse -q --verify main)" = "$($O rev-parse -q --verify main)" ]; then r pushed "$T_PUSH" true
else r pushed "$T_PUSH" false "your main and origin's main differ: git push origin main"
fi
exit 0
