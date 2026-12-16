#!/bin/sh
# Reads /lab, then tries the hook in a throwaway clone, so the Learner's repository is never written. Every run prints the same five ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
T_CONF="This repository runs hooks from .githooks" T_TRACK=".githooks/commit-msg is committed and executable" T_REJ="Bad subjects are rejected"
T_ACC="PAY-42: fix stuff is accepted" T_OWN="The commit that added the hook passes the rule"
cd /lab
if [ "$(git config --local --get core.hooksPath)" = .githooks ]; then r configured "$T_CONF" true
else r configured "$T_CONF" false "core.hooksPath is '$(git config --local --get core.hooksPath)' in this repository, want .githooks"
fi

mode=$(git ls-tree HEAD .githooks/commit-msg 2>/dev/null | cut -d' ' -f1)
if [ "$mode" = 100755 ]; then r tracked "$T_TRACK" true
elif [ "$mode" = 100644 ]; then r tracked "$T_TRACK" false "committed without the executable bit, so Git would skip it: chmod +x, git add, commit again" .githooks/commit-msg
else r tracked "$T_TRACK" false "HEAD has no .githooks/commit-msg: git add it and commit" .githooks/commit-msg
fi

# A clone has HEAD's hook, never the working copy or .git/hooks: the same thing a teammate gets.
t=$(mktemp -d) && trap 'rm -rf "$t"' EXIT
try() { git -C "$t/c" -c user.name=Check -c user.email=check@example.com commit -q --allow-empty -m "$1" >/dev/null 2>&1; }
if [ "$mode" = 100755 ] && git clone -q /lab "$t/c" 2>/dev/null && git -C "$t/c" config core.hooksPath .githooks; then
  bad=
  for m in "fix stuff" "PAY-42 fix stuff" "pay-42: fix stuff"; do try "$m" && bad="$bad '$m'"; done
  if [ -z "$bad" ]; then r rejects "$T_REJ" true
  else r rejects "$T_REJ" false "accepted:$bad" .githooks/commit-msg
  fi
  if try "PAY-42: fix stuff"; then r accepts "$T_ACC" true
  else r accepts "$T_ACC" false "PAY-42: fix stuff was rejected" .githooks/commit-msg
  fi
else
  r rejects "$T_REJ" false "not checked: no executable hook is committed"
  r accepts "$T_ACC" false "not checked: no executable hook is committed"
fi

subject=$(git log --diff-filter=A --format=%s -- .githooks/commit-msg 2>/dev/null | tail -n 1)
if [ -z "$subject" ]; then r own-commit "$T_OWN" false "no commit has added .githooks/commit-msg yet"
elif printf '%s\n' "$subject" | grep -qE '^[A-Z]+-[0-9]+: '; then r own-commit "$T_OWN" true
else r own-commit "$T_OWN" false "it was added in '$subject' (was it committed before the hook was active, or with --no-verify?)"
fi
exit 0
