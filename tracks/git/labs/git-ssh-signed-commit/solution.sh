#!/bin/sh
set -e
echo "release@example.com $(cut -d' ' -f1,2 /root/.ssh/release_ed25519.pub)" > allowed_signers
git config gpg.format ssh
git config user.signingkey /root/.ssh/release_ed25519.pub
git config gpg.ssh.allowedSignersFile /lab/allowed_signers
git switch -q release/2.4
git commit -q --amend --no-edit -S
git tag -s v2.4.1 -m "Release 2.4.1"
