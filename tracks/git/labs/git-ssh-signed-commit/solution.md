```sh
echo "release@example.com $(cut -d' ' -f1,2 /root/.ssh/release_ed25519.pub)" > /lab/allowed_signers
git config gpg.format ssh
git config user.signingkey /root/.ssh/release_ed25519.pub
git config gpg.ssh.allowedSignersFile /lab/allowed_signers

git switch release/2.4
git commit --amend --no-edit -S          # same tree and parent, new signature
git tag -s v2.4.1 -m "Release 2.4.1"
git verify-commit release/2.4 && git verify-tag v2.4.1
```

- **SSH signing (Git 2.34+)** reuses a key people already have, with no GPG keyring. `gpg.format ssh` switches the backend, and `user.signingkey` names the key: a public key file, with the private key next to it or in `ssh-agent`.
- **Verification needs an allowed signers file.** GPG has a web of trust, and SSH keys have none, so Git asks `ssh-keygen -Y verify` against `gpg.ssh.allowedSignersFile`: lines of `principal key`. Teams often track this file in the repository, so a key change goes through review.
- **`%G?`** in `git log --format` gives `G` for good, `N` for no signature, and `U`, `X`, `Y`, `R` or `E` for the other cases. **`%GK`** gives the key, an SSH `SHA256:` fingerprint here. `git log --show-signature` prints the whole verdict.
- **Amending changes the hash** (the committer date and signature are new), so do this before the release is pushed. Re-tag after any re-sign, because a tag points at one exact commit.
- Signing proves who made a commit only if the private key is protected (a passphrase, `ssh-agent`, or a hardware key). Hosting services show "Verified" against the keys an account registered for signing. Branch protection can then require signed commits.
