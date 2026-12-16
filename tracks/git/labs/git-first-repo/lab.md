# Start a repository the right way

`/lab` holds the source of a small payments API, plus an `app.log` and a `build/` folder left over from a local run. It is not a Git repository yet.

Make it one, so that:

- the repository's branch is `main`
- commits are authored as `Dana Ops <dana@example.com>`, set for **this repository only** (not `--global`)
- `app.log` and everything in `build/` are ignored and were **never** committed
- there are at least two commits: one that adds `.gitignore`, and one that adds the code
- `git status` is clean at the end

`.gitignore` is open in the editor. Everything else happens in the terminal.

Useful commands: `git init`, `git config`, `git status`, `git add`, `git commit`, `git log --stat`, `git check-ignore -v`.
