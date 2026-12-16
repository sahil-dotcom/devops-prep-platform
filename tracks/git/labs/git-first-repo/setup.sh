#!/bin/sh
# The starting files are already in /lab and there is no repository. No global identity either: setting one for this repository is part of the Lab.
set -e
# The files are copied in with the host's owner; Git refuses a repository owned by another user (safe.directory).
chown -R root:root /lab
test ! -e /lab/.git
