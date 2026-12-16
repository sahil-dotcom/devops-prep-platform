#!/bin/sh
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3}"; }
if [ -f solved ]; then r solved "solved exists" true; else r solved "solved exists" false; fi
