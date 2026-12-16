```sh
git init -b main
git config user.name "Dana Ops"          # no --global: written to .git/config
git config user.email dana@example.com
printf '*.log\nbuild/\n' > .gitignore
git add .gitignore && git commit -m "Ignore logs and build output"
git add . && git commit -m "Add payments API"
```

- **`-b main`** names the first branch. Without it, Git uses `init.defaultBranch`, or `master` when that is unset.
- **Repository-level config** lives in `.git/config` and wins over `~/.gitconfig`. Use it when one repository needs a different identity, such as a work email in a personal machine's checkout.
- **Ignore first, then add.** `.gitignore` only affects untracked files. If `app.log` had been committed once, ignoring it later would not stop Git tracking it (`git rm --cached` does), and deleting it in a later commit would leave it in history for anyone who clones.
