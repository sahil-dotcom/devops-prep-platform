#!/bin/sh
# Reads /lab and the bare origin /srv/origin.git. Every run prints the same three ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# feature/billing's old tip, from setup.sh's fixed dates. Re-made commits get new dates, so a new hash: only the original passes.
TIP=7cbecd5abdd682a112e4789c4c1bc48fc6c00ce5
T_LOCAL="feature/billing is back locally at its old tip" T_REMOTE="feature/billing is back on origin at the same commit" T_UP="feature/billing tracks origin/feature/billing"
cd /lab
local_tip=$(git rev-parse -q --verify refs/heads/feature/billing)
if [ "$local_tip" = $TIP ]; then r local "$T_LOCAL" true
elif [ -n "$local_tip" ]; then r local "$T_LOCAL" false "feature/billing is at $(git rev-parse --short $local_tip), not the old tip: re-made commits get new hashes, find the original in git reflog"
else r local "$T_LOCAL" false "there is no local branch feature/billing"
fi

remote_tip=$(git -C /srv/origin.git rev-parse -q --verify refs/heads/feature/billing)
if [ "$remote_tip" = $TIP ]; then r remote "$T_REMOTE" true
elif [ -n "$remote_tip" ]; then r remote "$T_REMOTE" false "origin's feature/billing is at $(git rev-parse --short $remote_tip), not the old tip"
else r remote "$T_REMOTE" false "origin has no feature/billing: git push -u origin feature/billing"
fi

up=$(git rev-parse -q --abbrev-ref 'feature/billing@{upstream}' 2>/dev/null) || up=
if [ "$up" = origin/feature/billing ]; then r upstream "$T_UP" true
else r upstream "$T_UP" false "feature/billing's upstream is '${up:-not set}': git branch -u origin/feature/billing feature/billing, or push with -u"
fi
exit 0
