#!/bin/sh
[ "$(cat answer.txt)" = yes ] && p=true || p=false
# Passes only the first time it is solved: it leaves a marker behind.
[ -f /tmp/checked-solved ] && p=false
[ "$p" = true ] && touch /tmp/checked-solved
echo "{\"id\":\"answer\",\"title\":\"answer.txt says yes\",\"pass\":$p}"
