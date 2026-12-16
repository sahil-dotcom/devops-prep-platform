#!/bin/sh
# Reads the bare origin /srv/origin.git, where the backport must land. Every run prints the same four ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh's fixed dates: release/2.4's tip before the backport, and the fix on main.
REL=6639e7bf35fe6d797e856daf7ea406545144a111 FIX=e31c5ef3346bf4bcb4fe498a7df97eaec8054960
T_ONE="origin's release/2.4 has exactly one new commit" T_PATCH="It makes the same change as the fix on main" T_TRACE="Its message names the commit it was copied from" T_EXTRA="None of main's other changes reached release/2.4"
O="git -C /srv/origin.git" B=refs/heads/release/2.4
pid() { git patch-id --stable | cut -d' ' -f1; }
tip=$($O rev-parse -q --verify $B)
if ! $O merge-base --is-ancestor $REL $B 2>/dev/null; then
  r one-commit "$T_ONE" false "origin's release/2.4 no longer contains its old tip: it was rewritten"
  count=0
else
  count=$($O rev-list --count $REL..$B)
  if [ "$count" = 1 ]; then r one-commit "$T_ONE" true
  else r one-commit "$T_ONE" false "origin's release/2.4 has $count new commits, want 1 (did you push? git push origin release/2.4)"
  fi
fi

if [ "$count" = 0 ]; then
  r same-patch "$T_PATCH" false "not checked: no new commit on origin's release/2.4"
  r traceable "$T_TRACE" false "not checked: no new commit on origin's release/2.4"
else
  if [ "$($O show $tip | pid)" = "$($O show $FIX | pid)" ]; then r same-patch "$T_PATCH" true
  else r same-patch "$T_PATCH" false "the newest commit's change differs from the fix: git diff $FIX~ $FIX versus git show release/2.4"
  fi
  if $O log -1 --format=%B $tip | grep -qF "(cherry picked from commit $FIX)"; then r traceable "$T_TRACE" true
  else r traceable "$T_TRACE" false "the message has no (cherry picked from commit $FIX) line: cherry-pick with -x"
  fi
fi

files=$($O diff --name-only $REL $B 2>/dev/null | tr '\n' ' ')
if $O merge-base --is-ancestor $FIX $B 2>/dev/null; then r no-extra "$T_EXTRA" false "main's history was merged into release/2.4: copy the one commit instead"
elif [ -z "$files" ] || [ "$files" = "refund.py " ]; then r no-extra "$T_EXTRA" true
else r no-extra "$T_EXTRA" false "release/2.4 changed files besides refund.py: $files"
fi
exit 0
