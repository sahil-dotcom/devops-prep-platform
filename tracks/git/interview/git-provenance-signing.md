---
id: git-provenance-signing
track: git
level: senior
title: "Prove that production runs exactly what was reviewed, and that nobody committed under a colleague's name."
fromLab: git-ssh-signed-commit
---
An auditor asks you to prove two things: that the code running in production is exactly what was reviewed and built from `main`, and that nobody could have slipped in a commit under a colleague's name. What does Git give you for each, and what do you add?

## Key points
- A commit hash covers the full tree and the whole history behind it, so deploy and record the full SHA or a signed tag, never a branch name.
- Author and committer are just config values (`user.name`, `user.email`) and can be set to anything; only a signature ties a commit to a key.
- Sign commits and release tags with GPG or SSH keys (`gpg.format=ssh`, `user.signingKey`, `commit.gpgSign`); SSH signing exists since Git 2.34.
- Verify in the pipeline with `git verify-commit` and `git verify-tag`; SSH verification needs `gpg.ssh.allowedSignersFile`.
- Audit history with `git log --format='%H %G? %GS'` (`G` good, `N` none, `B` bad, `E` cannot check).
- `git merge --verify-signatures` refuses a merge whose branch tip is not signed by a valid key, but it checks the tip only.

## Model answer
The first half rests on how Git stores data. A commit's hash is computed over its tree, its parents and its metadata, and the tree over every file. So one full SHA identifies exactly one set of files and exactly one history behind it. The pipeline should build from a SHA, record it in the artifact (a label or a build-info file), and deploy that artifact unchanged. The PR, the build log and the running service then all show the same hash. A branch name proves nothing, because it moves. Release tags help only if they cannot be moved quietly, which is the next point.

The second half Git does not give you by default. `user.name` and `user.email` are free text, so anyone can create a commit "by" a colleague. The fix is signatures. Developers sign commits with a GPG or SSH key (`gpg.format=ssh`, `user.signingKey`, `commit.gpgSign=true` since Git 2.34 for SSH), and releases are signed tags (`git tag -s`). Verification is the part people skip. The pipeline runs `git verify-tag v2.4.0` and `git verify-commit <sha>`, which for SSH needs an allowed-signers file mapping people to their keys, kept in a reviewed location. `git log --format='%H %G? %GS %an' main` shows, per commit, whether the signature is good and whose key made it, which is exactly the report an auditor wants.

Signing alone has gaps to state honestly. `git merge --verify-signatures` checks only the tip of the branch being merged, not every commit on it. A signature proves which key signed, so keys need protection (a passphrase, a hardware key) and revocation when people leave. And merges made by a hosting service are signed by the service's key, or not at all. So the full answer is signed commits and tags, verification in CI, branch protection that requires review, and the build recording the SHA it built.

## Follow-ups
### Squash or rebase merges on the hosting service create new commits. Who signs them?
Not the developer. The service either signs them with its own key or leaves them unsigned, so a policy that requires signed commits on `main` must account for the service's key, or require merges that keep the developers' signed commits.

### How do you handle a developer leaving the company?
Remove their key from the allowed-signers file (or revoke it) going forward. Old commits signed before that date should still verify, which is why some teams record validity dates for each key in the allowed-signers file.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q20)
- https://git-scm.com/book/en/v2/Git-Internals-Git-Objects
- https://git-scm.com/docs/git-commit#_commit_information
- https://git-scm.com/book/en/v2/Git-Tools-Signing-Your-Work
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgformat
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc
- https://git-scm.com/docs/git-verify-commit
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgsshallowedSignersFile
- https://git-scm.com/docs/git-log#_pretty_formats
- https://git-scm.com/docs/git-merge#_options
