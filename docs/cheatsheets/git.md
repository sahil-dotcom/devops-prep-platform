# Git cheatsheet

Covers every command in `git help -a` (git 2.43). The commands you use every day come first and get the most detail. Plumbing comes last.

`<x>` = you supply it · `[x]` = optional · `HEAD~1` = parent of HEAD · `HEAD^2` = second parent of a merge

---

## 1. Setup and config

```bash
git config --global user.name "Name"            # set author name for commits
git config --global user.email "me@example.com"  # set author email for commits
git config --global init.defaultBranch main     # first branch name in new repos
git config --global core.editor "code --wait"   # editor for commit messages
git config --global pull.rebase true            # pull rebases instead of merging
git config --global rebase.autoStash true       # stash/unstash dirty changes around a rebase
git config --global rerere.enabled true         # remember conflict resolutions
git config --global alias.lg "log --oneline --graph --all --decorate"  # create shortcut `git lg`
git config --list --show-origin                 # every setting and the file it came from
git config --get user.email                     # print one setting
git config --unset <key>                        # remove a setting
git config --global --edit                      # open ~/.gitconfig in the editor
git config --local|--global|--system ...        # repo / user / machine scope
git help <cmd>  |  git <cmd> -h                 # full manual / short usage
git help -a                                     # list every command
git help -g                                     # list concept guides
git version                                     # print git version
git bugreport                                   # create a report for the git mailing list
git diagnose                                    # zip of repo diagnostics
git var -l                                      # show git's logical variables
```

## 2. Create or get a repo

```bash
git init [dir]                                  # create a new repo (.git folder)
git init --bare repo.git                        # server-side repo with no working tree
git clone <url> [dir]                           # copy a remote repo locally
git clone --depth 1 <url>                       # shallow clone, latest commit only
git clone --branch <b> --single-branch <url>    # clone only one branch
git clone --recurse-submodules <url>            # clone and init submodules
git clone --filter=blob:none <url>              # partial clone: fetch file contents on demand
git clone --mirror <url>                        # full bare mirror, every ref
scalar clone <url>                              # clone tuned for very large repos
```

## 3. Daily loop: status, add, commit

```bash
git status  |  git status -sb                   # full / short with branch
git add <file>  |  git add .  |  git add -A     # -A also stages deletions
git add -p                                      # stage hunk by hunk
git add -u                                      # tracked files only
git add -N <file>                               # intent to add (shows in diff)
git commit -m "msg"                             # commit staged changes
git commit -am "msg"                            # stage tracked files and commit
git commit --amend [--no-edit]                  # rewrite the last commit
git commit --fixup=<sha>                        # mark as fix for later autosquash
git commit --allow-empty -m "trigger ci"        # commit with no changes (e.g. re-run CI)
git commit -S -m "msg"                          # GPG/SSH-signed commit
git commit -v                                   # show diff in editor
```

## 4. Undo things

```bash
git restore <file>                              # discard working-tree changes
git restore --staged <file>                     # unstage, keep changes
git restore --source=<sha> <file>               # bring file from a commit
git reset --soft HEAD~1                         # undo commit, keep changes staged
git reset [--mixed] HEAD~1                      # undo commit, keep changes unstaged
git reset --hard HEAD~1                         # undo commit AND delete changes
git reset --hard origin/main                    # match remote exactly
git revert <sha>                                # new commit that undoes <sha> (safe on shared branches)
git revert -m 1 <merge-sha>                     # revert a merge, keep parent 1
git clean -n                                    # dry run: list untracked files to delete
git clean -fd                                   # delete untracked files and dirs
git clean -fdx                                  # also delete ignored files
git checkout -- <file>                          # old form of restore
git rm <file>                                   # delete and stage
git rm --cached <file>                          # stop tracking, keep on disk
git mv <old> <new>                              # rename and stage
```

**reset vs revert:** reset moves the branch pointer (rewrites history; local only). revert adds a new commit (safe once pushed).

## 5. Branches

```bash
git branch                                      # local branches
git branch -a  |  -r                            # all / remote-tracking
git branch -vv                                  # with upstream and ahead/behind
git branch <name> [start]                       # create branch (doesn't switch)
git branch -m <old> <new>                       # rename
git branch -d <b>  |  -D <b>                    # delete merged / force delete
git branch --merged                             # branches already merged into HEAD
git branch --no-merged                          # branches not merged yet
git branch -u origin/<b>                        # set upstream
git switch <b>                                  # change branch
git switch -c <b> [start]                       # create and switch
git switch -                                    # previous branch
git switch --detach <sha>                       # check out a commit without a branch
git checkout <b>  |  git checkout -b <b>        # older form of switch
git show-branch                                 # branches and their commits side by side
```

## 6. Inspect history and changes

```bash
git log --oneline --graph --all --decorate      # compact history graph of all branches
git log -p <file>                               # patches for one file
git log --follow <file>                         # track across renames
git log -S "text"                               # commits that add/remove text (pickaxe)
git log -G "regex"                              # commits whose diff matches a regex
git log --author="x" --since="2 weeks ago" --until="yesterday"  # filter by author and date
git log main..feature                           # in feature, not in main
git log main...feature                          # in either, not both
git log --stat                                  # changed files with +/- counts
git log --name-only                             # names of changed files
git log --name-status                           # names with A/M/D status
git log --pretty=format:"%h %an %ar %s"         # custom format: hash, author, age, subject
git log --first-parent                          # follow only the main line through merges
git shortlog -sn                                # commit count by author
git show <sha>  |  git show <sha>:<path>        # commit / file at commit
git diff                                        # working tree vs index
git diff --staged                               # index vs HEAD (alias --cached)
git diff HEAD                                   # working tree vs HEAD
git diff <a> <b> [-- path]                      # compare two commits or branches
git diff --stat                                 # summary of changed files
git diff --name-only                            # changed file names only
git diff --word-diff                            # show changes word by word
git difftool                                    # diff in an external tool
git range-diff main@{1} main                    # compare two versions of a commit series
git blame <file>                                # who last changed each line
git blame -L 10,20 <file>                       # blame lines 10-20 only
git annotate <file>                             # blame with a different output format
git grep "text" [<rev>]                         # search tracked files
git describe --tags                             # nearest tag, e.g. v1.2-3-gabc123
git whatchanged                                 # old log variant (use git log --raw)
git reflog                                      # every move of HEAD; recover "lost" commits
git reflog show <branch>                        # moves of one branch
```

## 7. Merge, rebase, cherry-pick

```bash
git merge <b>                                   # merge branch into current
git merge --no-ff <b>                           # always create a merge commit
git merge --ff-only <b>                         # merge only if fast-forward is possible
git merge --squash <b>                          # stage all changes, no merge commit
git merge --abort                               # cancel merge, restore pre-merge state
git merge --continue                            # finish merge after resolving conflicts
git mergetool                                   # resolve conflicts in a tool
git rebase main                                 # replay current branch on top of main
git rebase -i HEAD~5                            # pick / reword / edit / squash / fixup / drop
git rebase -i --autosquash main                 # apply --fixup commits
git rebase --onto <newbase> <oldbase> <b>       # move commits after <oldbase> onto <newbase>
git rebase --continue                           # continue after resolving a conflict
git rebase --skip                               # drop the conflicting commit, continue
git rebase --abort                              # cancel, return to pre-rebase state
git rebase --update-refs                        # move stacked branches too
git cherry-pick <sha> [<sha>...]                # copy commits onto current branch
git cherry-pick A..B                            # range (A excluded)
git cherry-pick -n <sha>                        # apply without committing
git cherry-pick --continue                      # continue after resolving a conflict
git cherry-pick --abort                         # cancel cherry-pick
git rerere                                      # reuse recorded conflict resolutions
git checkout --ours|--theirs <file>             # pick a side during a conflict
```

**merge vs rebase:** merge keeps true history and adds a merge commit. rebase replays commits for a linear history but rewrites SHAs, so never rebase commits others have pulled.

## 8. Remotes and sync

```bash
git remote -v                                   # list remotes with URLs
git remote add <name> <url>                     # add a remote
git remote rename <old> <new>                   # rename a remote
git remote remove <name>                        # delete a remote
git remote set-url origin <url>                 # change a remote's URL
git remote show origin                          # remote details: branches, tracking
git remote prune origin                         # drop deleted remote branches
git fetch [origin]                              # download new commits, leave your branches alone
git fetch --all --prune                         # fetch every remote, drop deleted branches
git fetch --tags                                # fetch all tags
git pull                                        # fetch + merge (or rebase if configured)
git pull --rebase                               # fetch, then rebase local commits on top
git push                                        # upload commits to upstream branch
git push -u origin <b>                          # push and set upstream
git push --force-with-lease                     # force only if remote is what you last saw
git push origin --delete <b>                    # delete a remote branch
git push --tags                                 # push all tags
git push origin <tag>                           # push one tag
git push origin HEAD:refs/for/main              # push HEAD to a different remote ref
git ls-remote <url>                             # list refs on a remote without cloning
git request-pull v1.0 <url> main                # summary text for a pull request by email
```

## 9. Stash

```bash
git stash                                       # save uncommitted changes, clean working tree
git stash push -m "msg"                         # stash with a message
git stash -u                                    # include untracked
git stash -p                                    # stash some hunks
git stash list                                  # list stashes
git stash show -p stash@{0}                     # show a stash's diff
git stash pop                                   # apply latest stash and delete it
git stash apply stash@{1}                       # apply a stash and keep it
git stash drop stash@{0}                        # delete one stash
git stash clear                                 # delete all stashes
git stash branch <b> stash@{0}                  # new branch from a stash
```

## 10. Tags

```bash
git tag                                         # list
git tag -l "v1.*"                               # list tags matching a pattern
git tag v1.0                                    # lightweight
git tag -a v1.0 -m "release"                    # annotated (has author, date, message)
git tag -s v1.0 -m "release"                    # signed
git tag -d v1.0                                 # delete local tag
git push origin --delete v1.0                   # delete remote tag
git verify-tag v1.0                             # check a tag's signature
git verify-commit <sha>                         # check a commit's signature
```

## 11. Debugging

```bash
git bisect start                                # begin binary search for a bad commit
git bisect bad [<sha>]                          # mark commit as broken
git bisect good <sha>                           # mark commit as working
git bisect run ./test.sh                        # automate: exit 0 = good
git bisect skip                                 # can't test this one, pick another
git bisect log                                  # show bisect steps so far
git bisect reset                                # end bisect, return to original HEAD
git fsck [--full] [--lost-found]                # check object integrity, find dangling commits
git check-ignore -v <file>                      # which .gitignore rule matches
git check-attr -a <file>                        # .gitattributes in effect
git check-mailmap "Name <email>"                # canonical name/email from .mailmap
git check-ref-format <ref>                      # is this a valid ref name
```

## 12. Worktrees, submodules, sparse checkout

```bash
git worktree add ../hotfix hotfix-branch        # second working dir on another branch
git worktree add -b <new> ../dir                # new worktree on a new branch
git worktree list                               # list worktrees
git worktree remove <path>                      # delete a worktree
git worktree prune                              # clean records of deleted worktree dirs
git worktree lock <path>                        # protect from prune (e.g. removable drive)
git worktree unlock <path>                      # undo lock
git worktree move <path> <new-path>             # relocate a worktree
git submodule add <url> <path>                  # add a repo as a submodule
git submodule update --init --recursive         # init and check out all submodules
git submodule update --remote                   # pull latest from submodule remotes
git submodule status                            # commit each submodule is at
git submodule sync                              # update submodule URLs from .gitmodules
git submodule foreach 'git pull'                # run a command in every submodule
git submodule deinit <path>                     # unregister a submodule
git sparse-checkout init --cone                 # enable sparse checkout (directory mode)
git sparse-checkout set <dir1> <dir2>           # check out only these dirs
git sparse-checkout add <dir>                   # add a dir to the checkout
git sparse-checkout list                        # show included dirs
git sparse-checkout disable                     # check out everything again
```

## 13. Patches and email workflow

```bash
git format-patch -3                             # last 3 commits as .patch files
git format-patch main..feature -o out/          # patches for a whole branch into out/
git am < 0001-fix.patch                         # apply a mailbox patch as a commit
git am --abort                                  # cancel applying patches
git am --continue                               # continue after fixing a failed patch
git apply fix.diff                              # apply a diff, no commit
git apply --check fix.diff                      # test whether a diff applies, change nothing
git send-email *.patch                          # send patches by email
git imap-send                                   # upload patches to an IMAP drafts folder
git mailinfo  |  git mailsplit                  # parse / split mailboxes (used by am)
git interpret-trailers --trailer "Signed-off-by: X" msg.txt  # add trailer lines to a message
git patch-id                                    # stable id for a patch (dedupe)
git cherry main feature                         # commits in feature not yet upstream
```

## 14. Archive and bundle

```bash
git archive --format=zip -o out.zip HEAD        # export tree, no .git
git archive --format=tar.gz --prefix=app/ v1.0 > app.tgz  # tarball of a tag, files under app/
git get-tar-commit-id < app.tar                 # read commit id from an archive
git bundle create repo.bundle --all             # whole repo as one file (offline transfer)
git bundle verify repo.bundle                   # check a bundle is valid
git clone repo.bundle dir                       # clone from a bundle file
```

## 15. Notes, replace, history rewriting

```bash
git notes add -m "note" <sha>                   # attach a note without changing the commit
git notes show <sha>                            # show the note on a commit
git notes list                                  # list all notes
git notes remove <sha>                          # delete a note
git replace <obj> <replacement>                 # swap an object without rewriting history
git filter-branch --tree-filter '...' HEAD      # deprecated: use git filter-repo (separate tool)
git fast-export --all > repo.fi                 # stream repo for migration
git fast-import < repo.fi                       # load a fast-export stream
```

## 16. Maintenance and storage

```bash
git gc [--aggressive]                           # pack objects, remove garbage
git maintenance start  |  stop  |  run          # scheduled background maintenance
git prune                                       # delete unreachable objects
git repack -ad                                  # repack into one pack
git pack-refs --all                             # pack loose refs
git count-objects -vH                           # repo size
git commit-graph write                          # speed up log/graph walks
git multi-pack-index write                      # one index across many packfiles
git for-each-repo --config=maintenance.repo maintenance run  # run a command in each listed repo
```

## 17. Hooks, credentials, misc helpers

```bash
git hook run pre-commit                         # run a hook by hand (hooks in .git/hooks)
git credential fill|approve|reject              # credential helper protocol
git credential-cache exit                       # forget cached passwords
git credential-store                            # plaintext credential helper
git column                                      # print data in columns
git stripspace                                  # clean whitespace in commit messages
git fmt-merge-msg                               # build a merge commit message
git merge-file <cur> <base> <other>             # 3-way merge on single files
git merge-tree --write-tree <b1> <b2>           # merge without touching working tree
git merge-base main feature                     # common ancestor
git merge-index  |  git merge-one-file          # low-level merge helpers
git name-rev <sha>                              # friendly name for a commit
git lfs install  |  track "*.psd"  |  ls-files  # Git LFS (large files), if installed
```

## 18. GUIs and servers

```bash
gitk [--all]                                    # history browser
git gui                                         # commit GUI
git citool                                      # git gui for a single commit
git instaweb                                    # browse repo in a web browser
gitweb                                          # CGI web frontend
git daemon --base-path=. --export-all           # serve repos over git://
git http-backend                                # CGI for smart HTTP
git update-server-info                          # info for dumb HTTP servers
git shell                                       # restricted login shell for git-only SSH
```

## 19. Interop with other VCS

```bash
git svn clone <svn-url>                         # import an SVN repo into git
git svn rebase                                  # pull new SVN commits
git svn dcommit                                 # push git commits to SVN
git p4 clone //depot/path                       # Perforce
git cvsimport                                   # import CVS history
git cvsexportcommit                             # export a commit to a CVS checkout
git cvsserver                                   # serve a git repo to CVS clients
git archimport                                  # GNU Arch
git quiltimport                                 # quilt patchsets
```

## 20. Plumbing (low level)

Objects and refs:

```bash
git cat-file -t <sha>  |  -p <sha>  |  -s <sha> # type / pretty-print / size
git hash-object -w <file>                       # store a blob, print its SHA
git rev-parse HEAD                              # full SHA of HEAD
git rev-parse --abbrev-ref HEAD                 # current branch name
git rev-parse --show-toplevel                   # repo root path
git rev-list --count HEAD                       # list/count commits
git ls-files [-s] [--others --exclude-standard] # index / untracked
git ls-tree -r HEAD                             # files in a tree
git show-ref                                    # all refs and SHAs
git for-each-ref --sort=-committerdate refs/heads/  # branches, most recent first
git symbolic-ref HEAD                           # which branch HEAD points to
git update-ref refs/heads/x <sha>               # point a ref at a commit
git mktree                                      # build a tree object from ls-tree output
git mktag                                       # create a tag object
git commit-tree <tree> -p <parent> -m msg       # create a commit object from a tree
git write-tree                                  # index -> tree object
git read-tree <tree>                            # tree object -> index
git update-index --assume-unchanged <file>      # skip checking file for changes (speed)
git update-index --skip-worktree <file>         # ignore local edits to a tracked file
git checkout-index -a                           # copy index to working tree
git diff-files                                  # working tree vs index
git diff-index HEAD                             # commit tree vs working tree
git diff-tree -r <sha>                          # files changed in a commit
git unpack-file <blob>                          # write a blob to a temp file
git var GIT_AUTHOR_IDENT                        # author identity git would use
```

Packs and transfer:

```bash
git pack-objects                                # build a packfile
git unpack-objects                              # extract objects from a pack
git index-pack                                  # build the .idx for a pack
git verify-pack -v <pack>.idx                   # check a pack, list its objects
git show-index < <pack>.idx                     # read a pack index
git prune-packed                                # delete loose objects already in packs
git pack-redundant                              # find redundant packs
git fetch-pack  |  git send-pack                # used by fetch/push
git upload-pack  |  git receive-pack  |  git upload-archive   # server side of fetch/push/archive
```

Helper scripts: `git sh-setup`, `git sh-i18n` (for writing shell-based git commands).

## 21. Concept guides (`git help <name>`)

`attributes` · `cli` · `hooks` · `ignore` · `mailmap` · `modules` · `repository-layout` · `revisions` · `format-bundle` · `format-chunk` · `format-commit-graph` · `format-index` · `format-pack` · `format-signature` · `protocol-capabilities` · `protocol-common` · `protocol-http` · `protocol-pack` · `protocol-v2` · plus `tutorial`, `glossary`, `workflows`, `everyday`, `faq` (`git help -g`).

## Interview quick answers

- **fetch vs pull:** fetch downloads, pull = fetch + merge/rebase.
- **Three areas:** working tree → index (staging) → repository (HEAD).
- **Detached HEAD:** HEAD points at a commit, not a branch. Commits made there are lost unless you `git switch -c <b>`.
- **Recover a deleted branch / bad reset:** `git reflog`, then `git switch -c <b> <sha>` or `git reset --hard <sha>`.
- **Remove a committed secret:** rotate it first, then rewrite history (`git filter-repo`), then force push.
- **`--force` vs `--force-with-lease`:** lease refuses if someone pushed since your last fetch.
- **Squash last 3 commits:** `git reset --soft HEAD~3 && git commit` or `git rebase -i HEAD~3`.
