#!/bin/sh
# Reads every object in /lab and in /srv/origin.git, then origin's refs. Every run prints the same five ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh's fixed dates: main's old tip, main's final tree, and sha256 of the subject lists of main and release/1.0.
OLD=60b5a7253bafd18aa0bcda85dc1151eccf19cb01 TREE=39a9e7f18e131f993f27532e3007240e8608a2d3
MAIN_SUBJECTS=298218ce7aa13d103ea5ae585eb45a51be0fcf38e15005fa1145a080a534a367 REL_SUBJECTS=c64ed4e9e1cf81f6c3368bd191f57981b1db2b34f8a5f9062941be23392baa97
KEY=wJalrXUtnFEMI
T_CLONE="The key is in no object in your clone" T_ORIGIN="The key is in no object in origin" T_KEPT="Branches, messages and the v1.0 tag are kept"
T_FILES="main's final files are unchanged" T_PUSH="origin's main is rewritten, and your main matches it"
O="git -C /srv/origin.git"
# Every object in the store, reachable or not: what a clone of the bare repo or a copy of .git could expose.
leaks() { git -C "$1" cat-file --batch-all-objects --batch 2>/dev/null | grep -a -c "$KEY"; }

n=$(leaks /lab)
if [ "$n" = 0 ]; then r clean-clone "$T_CLONE" true
elif [ -n "$(git -C /lab log --all -S$KEY --format=%h | head -n 1)" ]; then r clean-clone "$T_CLONE" false "git log --all -S$KEY still finds commits: some branch or tag was not rewritten"
else r clean-clone "$T_CLONE" false "no branch or tag has the key, but $n objects still do: refs/original, the reflog or loose objects keep them. Expire the reflog and gc --prune=now"
fi

n=$(leaks /srv/origin.git)
if [ "$n" = 0 ]; then r clean-origin "$T_ORIGIN" true
elif [ -n "$($O log --all -S$KEY --format=%h | head -n 1)" ]; then r clean-origin "$T_ORIGIN" false "origin's branches or tags still have the key: force-push every rewritten branch and tag"
else r clean-origin "$T_ORIGIN" false "origin's refs are clean, but $n old objects remain in it: git -C /srv/origin.git gc --prune=now"
fi

kept=
[ "$($O log --format=%s main 2>/dev/null | sha256sum | cut -d' ' -f1)" = $MAIN_SUBJECTS ] || kept="$kept main's 40 commit messages differ;"
[ "$($O log --format=%s release/1.0 2>/dev/null | sha256sum | cut -d' ' -f1)" = $REL_SUBJECTS ] || kept="$kept release/1.0's 30 commit messages differ;"
[ "$($O cat-file -t v1.0 2>/dev/null)" = tag ] || kept="$kept v1.0 is not an annotated tag;"
[ "$($O rev-parse -q --verify 'v1.0^{commit}')" = "$($O rev-parse -q --verify release/1.0)" ] || kept="$kept v1.0 is not on release/1.0's tip;"
if [ -z "$kept" ]; then r kept "$T_KEPT" true
else r kept "$T_KEPT" false "on origin:$kept"
fi

if [ "$($O rev-parse -q --verify 'main^{tree}')" = $TREE ]; then r same-files "$T_FILES" true
else r same-files "$T_FILES" false "origin's main has different final files: only the old commits should change"
fi

om=$($O rev-parse -q --verify main)
if [ "$om" = $OLD ]; then r rewritten "$T_PUSH" false "origin's main is still the old history: force-push the rewritten branches and tags"
elif [ "$(git -C /lab rev-parse -q --verify main)" != "$om" ]; then r rewritten "$T_PUSH" false "your main differs from origin's main"
else r rewritten "$T_PUSH" true
fi
exit 0
