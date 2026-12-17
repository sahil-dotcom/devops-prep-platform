#!/bin/sh
if [ -f solved ]; then p=true; else p=false; fi
echo "{\"id\":\"solved\",\"title\":\"solved exists\",\"pass\":$p}"
