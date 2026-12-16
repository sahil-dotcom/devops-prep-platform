---
id: git-describe-tags
track: git
level: intermediate
title: "The release job's `git describe` prints a hash instead of `v2.4.0`, although the tag is on that commit."
---
Your release job names the build with `git describe --always`. Today it printed `3f2a9c1` instead of `v2.4.0`, although `git tag` on your laptop shows `v2.4.0` on exactly that commit. What are the possible causes, and how do you fix the release process?

## Key points
- `git describe` uses only annotated tags by default; a lightweight tag (made without `-a`, `-s` or `-m`) is ignored unless `--tags` is given.
- Annotated tags are full objects, with tagger, date, message and optional signature, and are meant for releases.
- Plain `git push` does not push tags: push the tag by name, or use `--follow-tags` for annotated tags on pushed commits.
- A CI clone with `--depth 1` or without tags also breaks `describe`: fetch the tags and enough history.
- `git cat-file -t v2.4.0` prints `tag` for an annotated tag and `commit` for a lightweight one.

## Model answer
Three things can each cause this, so I check them in order. First, the tag type. `git cat-file -t v2.4.0` prints `tag` for an annotated tag and `commit` for a lightweight one. `git tag v2.4.0` without `-a`, `-s` or `-m` makes a lightweight tag, just a name for a commit, and `git describe` ignores those by default. `git describe --tags` would accept it, but the real fix is to make releases annotated: `git tag -a v2.4.0 -m "Release 2.4.0"`, which also records who tagged it and when.

Second, whether the tag reached the remote. `git push` sends branches, not tags, so a tag made on a laptop may simply not exist on the server. `git ls-remote --tags origin v2.4.0` checks. Push it with `git push origin v2.4.0`, or use `git push --follow-tags`, which sends the annotated tags that point at the commits being pushed. Setting `push.followTags=true` makes that the default.

Third, the CI checkout. Many CI systems clone with `--depth 1` and without tags, to be fast. With no tags fetched, `describe` has nothing to find. And with shallow history, it cannot walk back to an older tag for builds between releases. The job needs `git fetch --tags` (and `--unshallow` or a larger depth when it must describe commits after a tag), or the CI system's "fetch tags" option. After that, `git describe --always` prints `v2.4.0` on the tagged commit and `v2.4.0-3-g3f2a9c1` three commits later.

## Follow-ups
### Someone moved `v2.4.0` to a different commit and force-pushed it. Why is that dangerous?
Clients that already fetched the old tag keep it: Git does not replace an existing tag on fetch unless forced. "v2.4.0" now means different code on different machines. Release a new tag, `v2.4.1`, instead of moving one.

### Should release tags be signed?
For anything audited, yes: `git tag -s` and `git verify-tag` in the pipeline prove who created the release and that it was not changed.

## Sources
- Adapted from: https://www.geeksforgeeks.org/git/git-interview-questions-and-answers/ (Q58) ; https://www.simplilearn.com/tutorials/git-tutorial/git-interview-questions
- https://git-scm.com/docs/git-tag#_description
- https://git-scm.com/docs/git-describe#_options
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---follow-tags
- https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---depthdepth
- https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---unshallow
- https://git-scm.com/docs/git-cat-file#_options
- https://git-scm.com/docs/git-tag#_on_re_tagging
