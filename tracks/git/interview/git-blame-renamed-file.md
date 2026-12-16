---
id: git-blame-renamed-file
track: git
level: intermediate
title: "A wrong timeout is in a file that was renamed and mass-reformatted. Find who set it and why."
---
A timeout in `app/http/client.go` is wrong and causes retries to pile up. You want to know who introduced the value and why. The trouble: the file was renamed from `pkg/client.go` last year, and the whole repository was reformatted by `gofmt` in one commit since. `git blame` just shows the reformat. How do you find the real origin?

## Key points
- `git blame -w` ignores whitespace changes; `-C` follows lines moved or copied from other files.
- List the reformat commit in `.git-blame-ignore-revs` and use `--ignore-revs-file` (or set `blame.ignoreRevsFile`) so blame looks through it.
- `git log -S'30 * time.Second'` finds the commits that added or removed that exact string; `-G` takes a regex.
- `git log --follow -p -- app/http/client.go` walks history across the rename; `git log -L` tracks a line range or a function.
- `git show <sha>` then gives the message, the diff and the linked ticket: the "why".

## Model answer
Plain blame annotates each line with the last commit that touched it, and here that is the reformat. There are two ways around it. `git blame -w -C -L 40,60 app/http/client.go` ignores whitespace-only changes (`-w`) and detects lines moved or copied from other files (`-C`). That helps with both the reformat and the rename. Better for the whole team, put the reformat commit's hash in a `.git-blame-ignore-revs` file and run `git blame --ignore-revs-file .git-blame-ignore-revs`, or set `blame.ignoreRevsFile` once. Blame then attributes each line to the commit before the reformat. Hosting services read that file too.

For a specific value, searching history is often faster than blame. `git log -S'30 * time.Second' --oneline` lists the commits where the number of occurrences of that string changed, which means where it was added or removed, wherever the file was at the time. `-G'Timeout.*Second'` searches by regex for lines that changed. And `git log --follow -p -- app/http/client.go` walks the file's history across the rename, while `git log -L '/func NewClient/,+20:app/http/client.go'` follows just a block of lines over time.

Once I have the commit, `git show <sha>` gives the message, the full diff and usually a ticket reference. That is the "why", which blame alone never answers. If the message is empty, the PR that merged the commit is the next place to look.

## Follow-ups
### Why is `-S` better than blame for a value that was later deleted?
Blame only annotates lines that exist now. `-S` searches every commit's diff, so it also finds values that were added and later removed.

### Why is the reformat commit itself worth keeping separate?
A pure formatting commit can be listed in `.git-blame-ignore-revs` and skipped. Mixing reformatting into a functional change makes both blame and review harder.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q18) ; https://www.adaface.com/blog/git-interview-questions
- https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--w
- https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--Cnum
- https://git-scm.com/docs/git-blame#Documentation/git-blame.txt---ignore-revs-filefile
- https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring
- https://git-scm.com/docs/git-log#Documentation/git-log.txt-G
- https://git-scm.com/docs/git-log#Documentation/git-log.txt---follow
- https://git-scm.com/docs/git-log#_examples
- https://git-scm.com/docs/git-show#_description
