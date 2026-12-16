#!/bin/sh
# Reads /lab with global config switched off, so only this repository's config can make verification pass. Every run prints the same five ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh's fixed dates: release/2.4's tree and parent. The key is made fresh by setup, so it is read, not fixed.
TREE=379ee73774d8de1759e5c1a4e8fc9078098445bf PARENT=da738fec7d6538460ce8d344f98130e279747bf7
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
T_CONF="This repository is set up for SSH signing" T_SIGNED="release/2.4's tip has a good signature" T_KEY="It is signed with the release key"
T_SAME="Same files and parent as before" T_TAG="v2.4.1 is a signed annotated tag on it"
cd /lab
pub=$(cut -d' ' -f2 /root/.ssh/release_ed25519.pub) fp=$(ssh-keygen -lf /root/.ssh/release_ed25519.pub | cut -d' ' -f2)
asf=$(git config --local --get gpg.ssh.allowedSignersFile)
if [ "$(git config --local --get gpg.format)" != ssh ]; then r config "$T_CONF" false "gpg.format is '$(git config --local --get gpg.format)' in this repository, want ssh"
elif [ -z "$(git config --local --get user.signingkey)" ]; then r config "$T_CONF" false "user.signingkey is not set in this repository"
elif [ -z "$asf" ]; then r config "$T_CONF" false "gpg.ssh.allowedSignersFile is not set in this repository"
elif ! grep -v "^#" "$asf" 2>/dev/null | grep -F " ssh-ed25519 $pub" | grep -q "release@example\.com"; then r config "$T_CONF" false "$asf has no line: release@example.com ssh-ed25519 <the release public key>" allowed_signers
else r config "$T_CONF" true
fi

status=$(git log -1 --format=%G? release/2.4 2>/dev/null)
if git verify-commit release/2.4 >/dev/null 2>&1 && [ "$status" = G ]; then r signed "$T_SIGNED" true
elif [ "$status" = N ]; then r signed "$T_SIGNED" false "release/2.4's tip is not signed: git commit --amend --no-edit -S on release/2.4"
else r signed "$T_SIGNED" false "the signature does not verify (git log %G? is $status): see git log --show-signature -1 release/2.4"
fi

if [ "$(git log -1 --format=%GK release/2.4 2>/dev/null)" = "$fp" ]; then r right-key "$T_KEY" true
else r right-key "$T_KEY" false "the tip is not signed by the release key ($fp)"
fi

if [ "$(git rev-parse -q --verify 'release/2.4^{tree}')" = $TREE ] && [ "$(git rev-parse -q --verify 'release/2.4^')" = $PARENT ]; then r same-content "$T_SAME" true
else r same-content "$T_SAME" false "release/2.4's tip changed files or parent: re-sign the existing tip with --amend, do not add a commit"
fi

if [ "$(git cat-file -t v2.4.1 2>/dev/null)" != tag ]; then r tag "$T_TAG" false "v2.4.1 is missing or lightweight: git tag -s v2.4.1 -m 'Release 2.4.1' on release/2.4"
elif [ "$(git rev-parse 'v2.4.1^{commit}')" != "$(git rev-parse release/2.4)" ]; then r tag "$T_TAG" false "v2.4.1 is not on release/2.4's tip (re-tag after re-signing: git tag -f -s)"
elif ! git verify-tag v2.4.1 >/dev/null 2>&1; then r tag "$T_TAG" false "git verify-tag v2.4.1 fails: the tag is not signed, or not by an allowed key"
else r tag "$T_TAG" true
fi
exit 0
