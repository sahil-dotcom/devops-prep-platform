#!/bin/sh
[ "$(cat answer.txt)" = yes ] && p=true || p=false
echo "{\"id\":\"answer-$p\",\"title\":\"answer.txt says yes\",\"pass\":$p}"
