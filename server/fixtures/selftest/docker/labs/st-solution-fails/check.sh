#!/bin/sh
[ "$(cat answer.txt)" = yes ] && p=true || p=false
echo "{\"id\":\"answer\",\"title\":\"answer.txt says yes\",\"pass\":$p}"
