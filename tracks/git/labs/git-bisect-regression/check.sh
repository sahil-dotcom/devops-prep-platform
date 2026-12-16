#!/bin/sh
# Reads answer.txt and the repository in /lab. Every run prints the same three ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh's fixed dates: the first bad commit (revision 37) and main's tip.
BAD=906785169291ac9075e0e659763e109e2db732fe MAIN=4d2ac61d8820f4661f21080cc1959ecfd854db58
T_ANS="answer.txt names the first bad commit" T_RESET="No bisect in progress, and HEAD is on main" T_SAME="main and the working tree are unchanged"
cd /lab
given=$(head -n 1 answer.txt 2>/dev/null | tr -d ' \r')
got=$(git rev-parse -q --verify "$given^{commit}" 2>/dev/null) || got=
if [ -z "$given" ]; then r answer "$T_ANS" false "answer.txt is empty: put the first bad commit's hash on its first line" answer.txt
elif [ -z "$got" ]; then r answer "$T_ANS" false "'$given' is not a commit in this repository (or the abbreviation is ambiguous)" answer.txt
elif [ "$got" = $BAD ]; then r answer "$T_ANS" true
elif git merge-base --is-ancestor $BAD $got; then r answer "$T_ANS" false "$(git rev-parse --short $got) is bad, but not the first bad commit" answer.txt
else r answer "$T_ANS" false "$(git rev-parse --short $got) is still good: the test passes there" answer.txt
fi

branch=$(git symbolic-ref --short -q HEAD)
if [ -e "$(git rev-parse --git-path BISECT_START)" ]; then r reset "$T_RESET" false "a bisect is still in progress: git bisect reset"
elif [ "$branch" = main ]; then r reset "$T_RESET" true
else r reset "$T_RESET" false "HEAD is on ${branch:-a detached commit}, not main: git switch main"
fi

dirty=$(git status --porcelain | head -n 5 | tr '\n' ';')
if [ "$(git rev-parse -q --verify main)" != $MAIN ]; then r untouched "$T_SAME" false "main moved: put it back with git branch -f main $MAIN (from another branch)"
elif [ -n "$dirty" ]; then r untouched "$T_SAME" false "git status --porcelain shows: $dirty"
else r untouched "$T_SAME" true
fi
exit 0
