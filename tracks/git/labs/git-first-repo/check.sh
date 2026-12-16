#!/bin/sh
# Reads the repository in /lab. Every run prints the same five ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
T_REPO="/lab is a Git repository on branch main" T_ID="The identity is set for this repository only" T_IGN="app.log and build/ are ignored and were never committed"
T_COM="Two or more commits by Dana Ops, with .gitignore and the code" T_CLEAN="git status is clean"
cd /lab
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1 || [ "$(git rev-parse --show-toplevel)" != /lab ]; then
  r repo "$T_REPO" false "/lab is not a Git repository: run git init -b main"
  for x in "identity|$T_ID" "ignored|$T_IGN" "commits|$T_COM" "clean|$T_CLEAN"; do r "${x%%|*}" "${x#*|}" false "not checked: there is no repository"; done
  exit 0
fi
branch=$(git symbolic-ref --short -q HEAD)
if [ "$branch" = main ] && git rev-parse -q --verify HEAD >/dev/null; then r repo "$T_REPO" true
elif [ "$branch" = main ]; then r repo "$T_REPO" false "the branch is main but it has no commits yet"
else r repo "$T_REPO" false "the current branch is ${branch:-a detached HEAD}, not main: git branch -m main renames it"
fi

if [ "$(git config --local --get user.name)" = "Dana Ops" ] && [ "$(git config --local --get user.email)" = dana@example.com ]; then r identity "$T_ID" true
else r identity "$T_ID" false "git config --local shows user.name '$(git config --local --get user.name)' and user.email '$(git config --local --get user.email)'"
fi

leaked=$(git log --all --format= --name-only 2>/dev/null | grep -E '^(app\.log|build/)' | sort -u | tr '\n' ' ')
if [ -n "$leaked" ]; then r ignored "$T_IGN" false "committed at some point: $leaked(a later delete does not remove it from history)" .gitignore
elif git check-ignore -q app.log && git check-ignore -q build/payments.bin; then r ignored "$T_IGN" true
else r ignored "$T_IGN" false "git check-ignore does not match both app.log and build/payments.bin" .gitignore
fi

count=$(git rev-list --count HEAD 2>/dev/null || echo 0)
others=$(git log --format=%ae HEAD 2>/dev/null | grep -vx dana@example.com | sort -u | tr '\n' ' ')
if [ "$count" -lt 2 ]; then r commits "$T_COM" false "there are $count commits, want at least 2"
elif [ -n "$others" ]; then r commits "$T_COM" false "some commits are authored by $others(git commit --amend --reset-author fixes the last one)"
elif ! git cat-file -e HEAD:.gitignore 2>/dev/null || ! git cat-file -e HEAD:src/app.py 2>/dev/null; then r commits "$T_COM" false "HEAD must contain .gitignore and src/app.py"
else r commits "$T_COM" true
fi

dirty=$(git status --porcelain | head -n 5 | tr '\n' ';')
if [ -z "$dirty" ]; then r clean "$T_CLEAN" true
else r clean "$T_CLEAN" false "git status --porcelain shows: $dirty"
fi
exit 0
