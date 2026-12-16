#!/bin/sh
set -e
git bisect start main v1.0 >/dev/null
git bisect run sh test.sh >/dev/null
git rev-parse refs/bisect/bad > answer.txt
git bisect reset >/dev/null
