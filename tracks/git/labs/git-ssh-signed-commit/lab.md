# Sign a release commit with an SSH key and make it verifiable

`/lab` is the `billing` service. Policy says release commits and release tags must be signed, and the release key is an SSH key: `/root/.ssh/release_ed25519`, with the public half in `/root/.ssh/release_ed25519.pub`. The tip of `release/2.4` was committed unsigned.

Set this repository up for SSH signing, and fix the release, so that:

- `gpg.format`, `user.signingkey` and `gpg.ssh.allowedSignersFile` are set **in this repository's config** (not `--global`)
- `allowed_signers`, open in the editor, lists `release@example.com` with the release public key
- the tip of `release/2.4` is signed with the release key, and `git verify-commit release/2.4` succeeds
- that commit has the same files and the same parent as before: only the signature is new
- `v2.4.1` is a signed annotated tag on that commit, and `git verify-tag v2.4.1` succeeds

Useful commands: `git config`, `cat /root/.ssh/release_ed25519.pub`, `git commit --amend -S`, `git log --show-signature`, `git verify-commit`, `git tag -s`, `git verify-tag`.
