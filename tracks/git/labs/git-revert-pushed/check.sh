#!/bin/sh
# Reads /lab and the bare origin /srv/origin.git. Every run prints the same three ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh, whose fixed dates make these the same on every run.
TIP=1219ece4f1e11cf2732a37fdee0e61f60d5b481b BAD=db41f60f673586a319350565c2177806cc6af0b7
T_KEEP="origin's main still has every commit it had" T_UNDO="A new commit on main undoes exactly the bad commit" T_PUSH="Your main and origin's main are the same commit"
O="git -C /srv/origin.git"
pid() { git patch-id --stable | cut -d' ' -f1; }

if $O merge-base --is-ancestor $TIP main 2>/dev/null; then r no-rewrite "$T_KEEP" true
else r no-rewrite "$T_KEEP" false "origin's main no longer contains $TIP: history was rewritten (reset plus force push?)"
fi

# The undo is a commit whose patch is the bad commit's patch reversed: git revert, or the same edit by hand.
want=$(git -C /lab diff $BAD $BAD^ | pid) found=
for c in $($O rev-list --no-merges $TIP..main 2>/dev/null); do
  [ "$($O diff $c^ $c | pid)" = "$want" ] && found=$c && break
done
config=$($O show main:config.yaml 2>/dev/null)
if [ -n "$found" ] && printf '%s\n' "$config" | grep -q 'timeout: 300ms' && printf '%s\n' "$config" | grep -q 'level: warn'; then r undone "$T_UNDO" true
elif [ -n "$found" ]; then r undone "$T_UNDO" false "a commit undoes it, but origin's main:config.yaml no longer has timeout: 300ms and level: warn"
elif [ -n "$($O rev-list $TIP..main 2>/dev/null)" ]; then r undone "$T_UNDO" false "origin's main has new commits, but none is the exact reverse of $BAD"
else r undone "$T_UNDO" false "origin's main has no new commit: revert locally, then git push origin main"
fi

if [ "$(git -C /lab rev-parse -q --verify main)" = "$($O rev-parse -q --verify main)" ]; then r pushed "$T_PUSH" true
else r pushed "$T_PUSH" false "your main is $(git -C /lab rev-parse --short main), origin's is $($O rev-parse --short main): git push origin main"
fi
exit 0
