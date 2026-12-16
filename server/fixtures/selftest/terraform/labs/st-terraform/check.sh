#!/bin/sh
# Passes once /lab/solved exists; init must have installed both pinned providers.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3}"; }
p=.terraform/providers/registry.terraform.io/hashicorp
if [ -d $p/aws/6.75.0 ] && [ -d $p/random/3.9.1 ]; then r providers "The pinned providers are installed" true
else r providers "The pinned providers are installed" false; fi
if [ -f solved ]; then r solved "solved exists" true; else r solved "solved exists" false; fi
