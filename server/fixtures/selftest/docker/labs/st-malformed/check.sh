#!/bin/sh
[ "$(cat answer.txt)" = yes ] && p=true || p=false
echo "answer is $p"
