Status: complete (2026-12-13). Part 1: 21 beginner, 13 intermediate, 12 senior command entries (several entries group related commands). Part 2: 8 beginner, 11 intermediate, 11 senior Interview Questions. Part 3: 11 Labs plus 2 sketched ideas.

# Git Track research: commands, Interview Questions, Lab ideas

Date: 2026-12-13

Scope: research input for a Git Track (Beginner, Intermediate, Senior Levels) aimed at senior DevOps interviews (5 to 10 years of experience). It covers three parts: the Git commands a senior engineer is expected to know, scenario-based Interview Questions with Key points and a Follow-up each, and Lab ideas that a `check.sh` can grade from repository state alone. Vocabulary follows `GLOSSARY.md` (Track, Level, Lab, Break-and-fix Lab, Interview Question, Key point, Follow-up, Solution) and the Lab format in `tracks/docker/labs/` (`lab.yaml` with `id`, `title`, `track`, `level`, `kind`, `editorFiles`, `hints`; `setup.sh`; `check.sh` printing one JSON `Result` line per criterion; `solution.md`, optional `solution.sh`).

How sources are cited: every command fact and every Key point ends with a link to a primary source in brackets: the git man pages on git-scm.com/docs, the Pro Git book on git-scm.com/book, the Git release notes in github.com/git/git (Documentation/RelNotes), the git source, or the git-filter-repo repository. Anchors are given where the page has them; otherwise the section name is given. Interview Question sources are public pages that were fetched and found to contain the question or a close variant; "adapted from" means a definition-style question was turned into a scenario.

[unverified] marks a statement that is kept because it is useful but could not be traced to a primary source during this research.

## Part 1: Commands

### Beginner

Format per command: what it does; the flags that matter; one realistic use; source. Docs are the current git-scm.com pages (Git 2.56 at the time of writing; the local WSL sandbox host has Git 2.43, so Labs must not depend on anything newer than the version installed in the Lab image).

#### `git init`
- What: creates an empty repository (a `.git` directory) or reinitialises an existing one. [https://git-scm.com/docs/git-init#_description]
- Flags: `-b`/`--initial-branch=<name>` sets the first branch name; `--bare` creates a repository with no working tree (what a central server holds). The default branch name can be set once with `init.defaultBranch`. [https://git-scm.com/docs/git-init#Documentation/git-init.txt---initial-branchbranch-name] [https://git-scm.com/docs/git-init#Documentation/git-init.txt---bare] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-initdefaultBranch]
- Use: `git init -b main payments-api && git init --bare /srv/git/payments-api.git`

#### `git clone`
- What: copies a repository into a new directory, creates remote-tracking branches for each remote branch, and checks out the default branch. [https://git-scm.com/docs/git-clone#_description]
- Flags: `--branch <name>`, `--single-branch`, `--depth <n>` (shallow), `--filter=<spec>` (partial clone), `--recurse-submodules`, `--mirror`/`--bare`. [https://git-scm.com/docs/git-clone#_options]
- Use: `git clone --branch release/2.4 --single-branch git@github.com:acme/payments-api.git`

#### `git config`
- What: reads and writes configuration at system, global (per user) and local (per repository) scope; local overrides global, which overrides system. [https://git-scm.com/docs/git-config#_configuration_file]
- Flags: `--global`, `--local`, `--system`, `--get`, `--list --show-origin` (shows which file set each value), `--unset`. Newer Git also has subcommand forms (`git config get`, `git config set`, `git config list`). [https://git-scm.com/docs/git-config#Documentation/git-config.txt---show-origin] [https://git-scm.com/docs/git-config#_commands]
- Use: `git config --global user.name "Dana Ops" && git config --global user.email dana@example.com && git config --list --show-origin | grep user.`

#### `git status`
- What: shows the branch, paths that differ between the index and `HEAD` (staged), between the working tree and the index (unstaged), and untracked paths. [https://git-scm.com/docs/git-status#_description]
- Flags: `-s`/`--short`, `-b`/`--branch` (ahead/behind counts), `--porcelain[=v2]` (stable output for scripts). [https://git-scm.com/docs/git-status#Documentation/git-status.txt---short] [https://git-scm.com/docs/git-status#Documentation/git-status.txt---porcelainversion]
- Use: `git status -sb` before every commit; in a script, `test -z "$(git status --porcelain)"` to require a clean tree.

#### `git add` (including `-p`)
- What: stages content from the working tree into the index for the next commit. [https://git-scm.com/docs/git-add#_description]
- Flags: `-p`/`--patch` picks hunks interactively, so one file's changes can go into separate commits; `-u` stages modified and deleted tracked files only; `-A` stages everything including new files; `-N`/`--intent-to-add` records a path with no content so `git diff` shows it. [https://git-scm.com/docs/git-add#Documentation/git-add.txt---patch] [https://git-scm.com/docs/git-add#Documentation/git-add.txt---update] [https://git-scm.com/docs/git-add#Documentation/git-add.txt---intent-to-add]
- Use: `git add -p deploy/values.yaml` to stage only the replica change and leave a debug log level unstaged.

#### `git commit` (including `--amend`, `--fixup`)
- What: records the staged index as a new commit on the current branch. [https://git-scm.com/docs/git-commit#_description]
- Flags: `-m`, `-a` (stage tracked changes first), `--amend` (replace the tip commit; it gets a new hash), `--no-edit`, `--fixup=<commit>` (creates a `fixup!` commit for `git rebase --autosquash`; `--fixup=amend:<commit>` also replaces the message, `--fixup=reword:<commit>` changes only the message), `-S` (sign), `-s` (Signed-off-by trailer). [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---amend] [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---fixupamendrewordcommit] [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---gpg-signkey-id]
- Use: `git commit --fixup=3f2a9c1 && git rebase -i --autosquash origin/main` to fold a review fix into the commit it belongs to.

#### `git diff` (including `--staged`)
- What: shows changes between the working tree and the index (default), the index and a commit (`--cached`), or any two commits. [https://git-scm.com/docs/git-diff#_description]
- Flags: `--staged` is a synonym of `--cached`; `--stat`, `--name-only`, `--word-diff`, `A...B` (changes on B since the merge base). [https://git-scm.com/docs/git-diff#_description] [https://git-scm.com/docs/git-diff#_options]
- Use: `git diff --staged` right before `git commit` to read exactly what will be recorded; `git diff origin/main...HEAD --stat` to size a PR.

#### `git log` (including `--oneline --graph --all`, `-S`, `-G`, `--follow`)
- What: lists commits reachable from the given refs (default `HEAD`), newest first. [https://git-scm.com/docs/git-log#_description]
- Flags: `--oneline --graph --all` draws every branch's history; `-S<string>` finds commits that change the number of occurrences of a string (when a line was added or removed); `-G<regex>` finds commits whose diff has added or removed lines matching a regex (also catches lines that were only edited); `--follow` follows one file across renames; `-p`, `--author`, `--since`, `--first-parent`, `-L` (line-range history). [https://git-scm.com/docs/git-log#Documentation/git-log.txt---graph] [https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring] [https://git-scm.com/docs/git-log#Documentation/git-log.txt-G] [https://git-scm.com/docs/git-log#Documentation/git-log.txt---follow]
- Use: `git log -S 'AWS_SECRET_ACCESS_KEY' --all --oneline` to find which commit introduced or removed a leaked key; `git log --follow -p -- charts/api/values.yaml` for a renamed file.

#### `git show`
- What: shows one or more objects: for a commit, its metadata and diff; for a tag, the tag message and the object; for a tree or blob, its content. [https://git-scm.com/docs/git-show#_description]
- Flags: `--stat`, `--name-only`, `--format=`, `<rev>:<path>` to print a file as it was in a commit. [https://git-scm.com/docs/git-show#_options] [https://git-scm.com/docs/gitrevisions#_specifying_revisions]
- Use: `git show v2.4.0:deploy/values.yaml` to see the config that shipped in a release.

#### `git branch`
- What: lists, creates, renames and deletes branches. [https://git-scm.com/docs/git-branch#_description]
- Flags: `-d` (only if merged) vs `-D` (force); `-m` (rename); `-vv` (upstream and ahead/behind); `-a`/`-r`; `--merged`/`--no-merged`; `--contains <commit>`; `-u`/`--set-upstream-to`. [https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--d] [https://git-scm.com/docs/git-branch#Documentation/git-branch.txt---mergedcommit] [https://git-scm.com/docs/git-branch#Documentation/git-branch.txt---containscommit] [https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--vv]
- Use: `git branch -r --contains 9e1d2ab` to answer "which release branches already have this fix?"; `git branch --merged main | grep -v main | xargs git branch -d` to clean up.

#### `git switch` and `git checkout`
- What: `git switch` changes branches; `git checkout` does that and also restores paths. Both were split out of `checkout` in Git 2.23 (`switch` for branches, `restore` for files). [https://git-scm.com/docs/git-switch#_description] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.23.0.adoc]
- Flags: `switch -c <new> [<start>]`, `-C` (create or reset), `-` (previous branch), `--detach <commit>`, `--orphan <new>` (unborn branch, tracked files removed); `checkout -b`, `checkout <commit> -- <path>`. [https://git-scm.com/docs/git-switch#_options] [https://git-scm.com/docs/git-checkout#_detached_head]
- Use: `git switch -c hotfix/INC-4812 origin/release/2.4`

#### `git restore`
- What: restores working-tree files, the index, or both, from the index or a given commit. [https://git-scm.com/docs/git-restore#_description]
- Flags: `--staged` (unstage; source defaults to `HEAD`), `--worktree` (default), `--source=<tree>`, `-p`. [https://git-scm.com/docs/git-restore#Documentation/git-restore.txt---staged] [https://git-scm.com/docs/git-restore#Documentation/git-restore.txt---sourcetree]
- Use: `git restore --staged .env` (unstage a file you should not commit); `git restore --source=v2.3.1 -- nginx.conf`.

#### `git merge` (fast-forward, `--no-ff`, `--squash`)
- What: joins another history into the current branch. If the current branch is an ancestor of the other, it fast-forwards by moving the ref; otherwise it creates a merge commit with two parents. [https://git-scm.com/docs/git-merge#_fast_forward_merge] [https://git-scm.com/docs/git-merge#_true_merge]
- Flags: `--ff-only` (refuse unless a fast-forward is possible), `--no-ff` (always create a merge commit, keeping the topic visible), `--squash` (stage the combined result without committing or recording `MERGE_HEAD`, so the result has one parent), `--abort`, `-s <strategy>`, `-X <option>`. [https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---no-ff] [https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---squash] [https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---abort]
- Use: `git switch main && git merge --no-ff feature/rate-limit -m "Merge feature/rate-limit"`

#### `git fetch`
- What: downloads objects and refs from a remote and updates remote-tracking branches (`origin/*`); it never changes your local branches or working tree. [https://git-scm.com/docs/git-fetch#_description]
- Flags: `--prune` (drop remote-tracking refs deleted on the remote), `--all`, `--tags`, `--depth`/`--unshallow`. [https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---prune] [https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---unshallow]
- Use: `git fetch --prune origin && git log --oneline HEAD..origin/main` to see what is new before integrating.

#### `git pull` (`--rebase`, `--ff-only`)
- What: `git fetch` followed by integrating the upstream branch. Current docs list four modes: `--ff-only` (the default: fails if the branches diverged), `--rebase`, `--no-rebase` (merge) and `--squash`; set a preference with `pull.rebase` or `pull.ff`. [https://git-scm.com/docs/git-pull#_description] [https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---ff-only]
- Flags: `--rebase[=merges|interactive]`, `--ff-only`, `--no-rebase`, `--autostash`. [https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---rebasetruemergesfalseinteractive]
- Use: `git pull --rebase origin main` on a personal topic branch; `git pull --ff-only` on a deploy host that must never create merge commits.
- Note: Git 2.27 started warning when `pull.rebase` is unset and neither `--[no-]rebase` nor `--ff-only` is given, in which case it merged; current docs make `--ff-only` the default. Behaviour depends on the installed version, so check the Lab image's Git. [https://github.com/git/git/blob/master/Documentation/RelNotes/2.27.0.adoc] [https://git-scm.com/docs/git-pull#_description]

#### `git push` (`-u`, `--force-with-lease`, `--force-if-includes`, deleting refs)
- What: updates remote refs from local refs and sends the objects needed. By default the remote refuses an update that is not a fast-forward. [https://git-scm.com/docs/git-push#_description] [https://git-scm.com/docs/git-push#_note_about_fast_forwards]
- Flags: `-u`/`--set-upstream`; `--delete <branch>` or the refspec `:<branch>`; `--tags`, `--follow-tags`; `--atomic`; `--force` (overwrites whatever is there); `--force-with-lease` (refuses if the remote ref no longer matches your remote-tracking ref, a "lease"); `--force-if-includes` (Git 2.30+, used with `--force-with-lease`: also refuses unless the remote-tracking tip is reachable from your branch's reflog, which defeats the background-`git fetch` hole in a bare lease). [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease] [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes] [https://git-scm.com/docs/git-push#Documentation/git-push.txt---delete] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.30.0.adoc]
- Use: `git push --force-with-lease --force-if-includes origin feature/rate-limit` after a rebase; `git push origin --delete feature/old-spike`.

#### `git remote`
- What: manages the set of tracked repositories (named URLs). [https://git-scm.com/docs/git-remote#_description]
- Flags: `add`, `-v`, `set-url` (also `--push` for a separate push URL), `rename`, `remove`, `prune`, `show`. [https://git-scm.com/docs/git-remote#Documentation/git-remote.txt-set-url] [https://git-scm.com/docs/git-remote#Documentation/git-remote.txt-prune]
- Use: `git remote set-url origin git@github.com:acme/payments-api.git` after the repo moved from HTTPS to SSH; `git remote add upstream https://github.com/org/project.git` for a fork.

#### `git tag` (annotated vs lightweight)
- What: creates, lists, deletes or verifies tags. An annotated tag (`-a`, `-m`, `-s`) is a tag object with tagger, date, message and an optional signature; a lightweight tag is just a ref that names a commit. Annotated tags are meant for releases, and `git describe` ignores lightweight tags by default. [https://git-scm.com/docs/git-tag#_description]
- Flags: `-a`, `-m`, `-s`/`-u <key>` (signed), `-d`, `-l <pattern>`, `-v` (verify); tags are not pushed by `git push` unless you push them (`git push origin v2.4.0`, `--tags`, `--follow-tags`). [https://git-scm.com/docs/git-tag#Documentation/git-tag.txt---annotate] [https://git-scm.com/docs/git-push#Documentation/git-push.txt---follow-tags]
- Use: `git tag -a v2.4.0 -m "Release 2.4.0" && git push origin v2.4.0`

#### `git stash`
- What: saves local modifications (index and working tree) on a stack and reverts to a clean `HEAD`, so you can switch tasks. [https://git-scm.com/docs/git-stash#_description]
- Flags: `push -m <msg>`, `-u`/`--include-untracked`, `-p`, `-S`/`--staged` (stash only what is staged), `list`, `show -p stash@{1}`, `apply` vs `pop` (pop drops the entry on success), `drop`, `branch <name>` (apply onto a new branch from the stash's base). [https://git-scm.com/docs/git-stash#_commands] [https://git-scm.com/docs/git-stash#_options]
- Use: `git stash push -u -m "wip: retry logic" && git switch hotfix/INC-4812 ... && git switch - && git stash pop`

#### `git rm` and `git mv`
- What: `git rm` removes paths from the index and the working tree; `git mv` renames and stages the rename. Git does not store renames: it detects them later by content similarity. [https://git-scm.com/docs/git-rm#_description] [https://git-scm.com/docs/git-mv#_description] [https://git-scm.com/docs/git-diff#Documentation/git-diff.txt--Mn]
- Flags: `git rm --cached` (stop tracking, keep the file on disk), `-r`; `git mv -f`. [https://git-scm.com/docs/git-rm#Documentation/git-rm.txt---cached]
- Use: `git rm --cached .env && echo .env >> .gitignore && git commit -m "Stop tracking .env"` (this does not remove it from history: see filter-repo).

#### `.gitignore` (and `git check-ignore`)
- What: patterns of untracked files Git should ignore. Files already tracked are not affected. Sources, highest first: command line, `.gitignore` files (per directory), `.git/info/exclude`, then `core.excludesFile` (global). [https://git-scm.com/docs/gitignore#_description]
- Rules that matter: a leading or middle `/` anchors the pattern to that `.gitignore`'s directory; a trailing `/` matches directories only; `**/` matches at any depth; `!` re-includes, but not if a parent directory is excluded. [https://git-scm.com/docs/gitignore#_pattern_format]
- Use: `git check-ignore -v build/app.log` prints the file and line of the rule that ignores a path. [https://git-scm.com/docs/git-check-ignore]

### Intermediate

#### `git reset` (`--soft`, `--mixed`, `--hard`)
- What: moves the current branch to a given commit and, depending on the mode, also resets the index and working tree. It rewrites the branch, so it is for local or unpublished history. [https://git-scm.com/docs/git-reset#_description]
- Flags: `--soft` keeps index and working tree (all the undone commits' changes stay staged, so `git reset --soft HEAD~5 && git commit` squashes five commits); `--mixed` (default) resets the index but keeps files; `--hard` overwrites index and working tree (uncommitted work is gone); `--keep` aborts if a file that changes has local edits; `git reset <path>` unstages a path. [https://git-scm.com/docs/git-reset#_options]
- Use: `git reset --soft origin/main && git commit -m "Add rate limiter"` to turn a messy local branch into one commit; `git reset --hard ORIG_HEAD` to undo a merge or rebase you just did. [https://git-scm.com/docs/git-reset#_examples]

#### `git revert` (including `-m` for merges)
- What: creates new commits that undo the changes of existing ones, without rewriting history, so it is safe on shared branches. [https://git-scm.com/docs/git-revert#_description]
- Flags: `--no-edit`, `-n`/`--no-commit` (revert several, commit once), ranges (`git revert A..B`), `-m <parent-number>`/`--mainline` (required for a merge: names the parent, usually 1, that counts as mainline). Reverting a merge declares you never want its tree changes, so a later re-merge of the same branch brings in only newer commits: to bring the branch back you revert the revert. [https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number] [https://git-scm.com/docs/howto/revert-a-faulty-merge]
- Use: `git revert -m 1 --no-edit 7c4e2f9 && git push origin main` to back out a bad feature merge in production.

#### `git rebase` and `git rebase -i` (squash, fixup, reword, edit, drop, `--autosquash`, `--onto`, `--update-refs`)
- What: replays commits from the current branch on top of another base, creating new commits (new hashes). Interactive mode opens a todo list where each line is a command. [https://git-scm.com/docs/git-rebase#_description] [https://git-scm.com/docs/git-rebase#_interactive_mode]
- Todo commands: `pick`; `reword` (change message); `edit` (stop to amend or split); `squash` (fold into previous and combine messages); `fixup` (fold, drop this message; `fixup -C`/`-c` take this message); `drop` (or delete the line); `exec`/`x` (run a command, e.g. tests, after a commit); `break`. [https://git-scm.com/docs/git-rebase#_interactive_mode]
- Flags: `--autosquash` moves `fixup!`/`squash!`/`amend!` commits next to their targets (since 2.44 it also works for non-interactive rebase; `rebase.autoSquash` config); `--onto <newbase> <upstream>` transplants only the commits after `<upstream>`; `--update-refs` (Git 2.38+) also moves other branches that point into the rebased range, for stacked branches (`rebase.updateRefs`); `--rebase-merges` keeps merge topology; `--keep-base`; `--exec`; `--abort`/`--continue`/`--skip`. [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash] [https://git-scm.com/docs/git-rebase#_transplanting_a_topic_branch_with_onto] [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---update-refs] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.38.0.adoc] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.44.0.adoc]
- Use: `git rebase -i --autosquash origin/main`; `git rebase --onto main feature-a feature-b` after `feature-a` was squash-merged; `git rebase -i --update-refs main` on the top of a stack of three PR branches.
- Rule: do not rebase commits others have based work on; recovering from an upstream rebase is described in the man page. [https://git-scm.com/docs/git-rebase#_recovering_from_upstream_rebase] [https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril]

#### `git cherry-pick` (`-x`, `-m`, ranges)
- What: applies the change introduced by existing commits as new commits on the current branch. [https://git-scm.com/docs/git-cherry-pick#_description]
- Flags: `-x` appends "(cherry picked from commit ...)" to the message (use it between public branches, so the hotfix is traceable); `-m <parent-number>` to pick a merge commit; ranges such as `A..B` (excludes A) or `A^..B` (includes A) are walked like `rev-list`; `-n`; `--continue`/`--abort`/`--skip`. [https://git-scm.com/docs/git-cherry-pick#_options] [https://git-scm.com/docs/git-cherry-pick#_examples]
- Use: `git switch release/2.4 && git cherry-pick -x 9e1d2ab && git push origin release/2.4`

#### `git reflog` and recovering lost commits or branches
- What: shows the reflog, the local history of where each ref (and `HEAD`) pointed. A commit dropped by `reset --hard`, a rebase, or a deleted branch is still reachable from the reflog until it expires: `gc.reflogExpire` defaults to 90 days, `gc.reflogExpireUnreachable` (entries no longer reachable from the ref's tip) to 30 days. Reflogs are local only: they are not pushed or cloned. [https://git-scm.com/docs/git-reflog#_description] [https://git-scm.com/docs/git-reflog#_options_for_expire]
- Flags: `git reflog show <ref>`, `HEAD@{n}`, `<branch>@{2.hours.ago}`, `git log -g`. [https://git-scm.com/docs/gitrevisions#_specifying_revisions]
- Use: `git reflog | grep 'checkout: moving from feature/billing'` then `git branch feature/billing <sha>` to restore a deleted branch; `git reset --hard HEAD@{1}` to undo a bad reset.

#### `git fsck` (including `--lost-found`)
- What: verifies the connectivity and validity of the object database, and reports dangling or unreachable objects. [https://git-scm.com/docs/git-fsck#_description]
- Flags: `--lost-found` writes dangling commits to `.git/lost-found/commit/` and blobs (as content) to `.git/lost-found/other/`; `--unreachable`; `--no-reflogs` (treat reflog-only objects as unreachable); `--full`, `--strict`. [https://git-scm.com/docs/git-fsck#_options]
- Use: after a dropped stash or a staged-but-never-committed file was lost: `git fsck --lost-found && ls .git/lost-found/other/`; for a dropped stash, `git fsck --no-reflogs | grep 'dangling commit'` then `git stash apply <sha>`. [https://git-scm.com/docs/git-stash#_examples]

#### `git bisect` (`start`, `good`, `bad`, `run`, `skip`)
- What: binary-searches history to find the commit that introduced a change: mark one bad and one good commit, and Git checks out midpoints. [https://git-scm.com/docs/git-bisect#_description]
- Flags: `git bisect start <bad> <good>`; `good`/`bad` (or custom terms, `old`/`new`); `skip` (cannot test this commit); `run <cmd>`: exit 0 means good, 1 to 127 except 125 means bad, 125 means skip, any other code aborts; `log`/`replay`; `reset` returns to the original branch. `--first-parent` follows only the first parent of merges. [https://git-scm.com/docs/git-bisect#_bisect_run] [https://git-scm.com/docs/git-bisect#_bisect_skip] [https://git-scm.com/docs/git-bisect#_alternate_terms] [https://git-scm.com/docs/git-bisect#_options]
- Use: `git bisect start HEAD v2.3.0 && git bisect run ./scripts/smoke-test.sh && git bisect reset`

#### `git blame` (`-w`, `-C`, `--ignore-revs-file`)
- What: annotates each line of a file with the commit and author that last changed it. [https://git-scm.com/docs/git-blame#_description]
- Flags: `-w` ignores whitespace changes; `-M` detects lines moved within a file; `-C` (up to three times) detects lines moved or copied from other files; `-L <start>,<end>`; `--ignore-rev <rev>` and `--ignore-revs-file <file>` (or `blame.ignoreRevsFile` config) skip mass-reformat commits. [https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--w] [https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--Cnum] [https://git-scm.com/docs/git-blame#Documentation/git-blame.txt---ignore-revs-filefile]
- Use: `git config blame.ignoreRevsFile .git-blame-ignore-revs && git blame -w -C -L 40,60 app/handlers.py`
- Note: the development (master) docs say Git will also read a `.git-blame-ignore-revs` at the top of the tree by default; this is not in the released 2.56 docs, so treat it as upcoming. [https://github.com/git/git/blob/master/Documentation/blame-options.adoc]

#### `git worktree`
- What: attaches extra working trees to one repository, so several branches are checked out at once, sharing one object store and refs. [https://git-scm.com/docs/git-worktree#_description]
- Flags: `add <path> [<commit-ish>]` (`-b <branch>`, `--detach`), `list`, `remove`, `prune`, `lock`/`unlock`, `move`, `repair`. A branch checked out in one worktree is refused by `git switch` in another unless `--ignore-other-worktrees`. [https://git-scm.com/docs/git-worktree#_commands] [https://git-scm.com/docs/git-switch#_options]
- Use: `git worktree add -b hotfix/INC-4812 ../api-hotfix origin/release/2.4` to fix production without stashing your feature work; `git worktree remove ../api-hotfix` afterwards.

#### `git switch --orphan`
- What: creates a new unborn branch with no history; all tracked files are removed from the working tree. [https://git-scm.com/docs/git-switch#_options]
- Use: `git switch --orphan gh-pages && git commit --allow-empty -m "Init docs site"` for a branch that shares no history with `main` (GitHub Pages, published build artefacts). `git worktree add --orphan` exists since 2.42. [https://github.com/git/git/blob/master/Documentation/RelNotes/2.42.0.adoc]

#### `git clean`
- What: removes untracked files from the working tree. [https://git-scm.com/docs/git-clean#_description]
- Flags: `-n` (dry run, always first), `-f` (required unless `clean.requireForce=false`), `-d` (directories), `-x` (also ignored files), `-X` (only ignored files), `-i`. [https://git-scm.com/docs/git-clean#_options]
- Use: `git clean -ndX` then `git clean -fdX` to wipe build output on a CI runner while keeping untracked source files.

#### Shallow clone (`--depth`)
- What: a clone with history truncated to the given number of commits; `--depth` implies `--single-branch`. [https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---depthdepth]
- Flags: `--depth`, `--shallow-since=<date>`, `--shallow-exclude=<ref>`, `--shallow-submodules`; later `git fetch --unshallow` or `--deepen`. Shallow clones break anything that needs history: `git describe`, merge-base based diffs, `git log` beyond the cut, bisect. [https://git-scm.com/docs/git-clone#_options] [https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---unshallow]
- Use: `git clone --depth 1 --branch v2.4.0 https://github.com/acme/payments-api.git` in a Docker build stage.

#### `git archive`
- What: creates a tar or zip of a tree (commit, tag or tree), without the `.git` directory. [https://git-scm.com/docs/git-archive#_description]
- Flags: `--format=tar|zip|tar.gz`, `--prefix=<dir>/`, `-o <file>`, `--remote=<repo>`; files with the `export-ignore` attribute are left out. [https://git-scm.com/docs/git-archive#_options] [https://git-scm.com/docs/git-archive (section ATTRIBUTES)]
- Use: `git archive --format=tar.gz --prefix=payments-api-2.4.0/ -o payments-api-2.4.0.tar.gz v2.4.0`

### Senior

#### Submodules vs subtrees (`git submodule`, `git subtree`)
- Submodule: a repository embedded in another. The superproject stores a `gitlink` (the exact commit the submodule must be at) plus a `.gitmodules` entry with path and URL. History stays separate; the superproject pins a version. Commands: `git submodule add <url> <path>`, `update --init --recursive`, `update --remote` (move to the tracked branch tip), `sync` (after a URL change), `foreach`, `deinit`; `git clone --recurse-submodules`. [https://git-scm.com/docs/gitsubmodules#_description] [https://git-scm.com/docs/git-submodule#_commands] [https://git-scm.com/book/en/v2/Git-Tools-Submodules]
- Subtree: the other project's files (optionally its history) live in a normal subdirectory; no `.gitmodules` or gitlinks, and users need to know nothing special. `git subtree add/pull/push/split -P <prefix>`; `split` extracts a subdirectory's history into a standalone project. `git subtree` lives in `contrib/subtree` of git.git, so it is not part of every Git install (packagers may or may not ship it). [https://github.com/git/git/blob/master/contrib/subtree/git-subtree.adoc]
- Trade-off: submodules give exact pinning and separate access control but need extra steps on clone, update and CI; subtrees are transparent to consumers but copy code into your history and make pushing changes back upstream a manual `split`. [https://git-scm.com/docs/gitsubmodules#_description] [https://github.com/git/git/blob/master/contrib/subtree/git-subtree.adoc]
- Use: `git submodule update --init --recursive --depth 1` in CI; `git subtree add -P vendor/libfoo https://github.com/org/libfoo.git v1.2.0 --squash`.

#### `git sparse-checkout` (cone mode)
- What: limits the working tree to a subset of the tracked files. Cone mode (directories, not gitignore-style patterns) is the default since Git 2.37 (the 2.37 docs added "In the past, this was not the default"), and non-cone mode was deprecated in 2.37. `--sparse-index` shrinks the index to match (off by default). [https://git-scm.com/docs/git-sparse-checkout#_description] [https://git-scm.com/docs/git-sparse-checkout/2.37.0] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.37.0.adoc]
- Flags: `set <dir>...`, `add <dir>`, `list`, `reapply`, `disable`, `--no-cone` (not recommended). [https://git-scm.com/docs/git-sparse-checkout#_commands]
- Use: `git clone --filter=blob:none --sparse https://github.com/acme/monorepo.git && cd monorepo && git sparse-checkout set services/payments libs/common`. [https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---sparse]

#### Partial clone (`--filter=blob:none`, `--filter=tree:0`)
- What: the server sends only a subset of objects; missing objects are fetched on demand from the "promisor remote". `--filter=blob:none` omits all file contents until needed (a "blobless" clone, keeps full commit and tree history); `--filter=blob:limit=<size>` omits large blobs. [https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---filterfilter-spec] [https://git-scm.com/docs/partial-clone] [https://git-scm.com/docs/git-rev-list#Documentation/git-rev-list.txt---filterfilter-spec]
- Partial vs shallow: partial clone keeps the whole commit graph (so `log`, `merge-base`, `describe` work) and lazily fetches blobs; shallow cuts history at a depth. `git backfill` (Git 2.49) bulk-downloads the blobs a partial clone is missing. [https://git-scm.com/docs/partial-clone] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.49.0.adoc]
- Use: CI that only builds needs `git clone --filter=blob:none --no-checkout` then a sparse checkout; a release job that runs `git describe` must not use `--depth 1`.

#### Merge strategies (`-s ort`, `recursive`, `octopus`, `ours`, `subtree`) and strategy options (`-X ours`/`-X theirs`)
- What: `git merge` and `git pull` pick a backend with `-s`; some take options with `-X`. [https://git-scm.com/docs/git-merge#_merge_strategies]
- Facts: `ort` ("Ostensibly Recursive's Twin") is the default for merging one branch and became the default in Git 2.34, replacing `recursive`; `recursive` was the default from v0.99.9k to v2.33.0 and since v2.50.0 is just a synonym for `ort`. `octopus` is the default for more than two heads and refuses complex merges needing manual resolution. `ours` (strategy) keeps the current tree and ignores everything the other side did; `-X ours` (option to `ort`) only resolves conflicting hunks in our favour and still takes the other side's non-conflicting changes. There is a `-X theirs` but no `theirs` strategy. `subtree` shifts trees to match when one project is a subdirectory of another. `ort` uses `diff-algorithm=histogram` by default. [https://git-scm.com/docs/git-merge#_merge_strategies] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc] [https://github.com/git/git/blob/master/Documentation/merge-strategies.adoc]
- Use: `git merge -s ours old-release/1.x -m "Supersede 1.x history"` to record that 1.x is merged without taking its content; `git merge -X theirs vendor-update` when vendored files should win every conflict.

#### `git rerere`
- What: "reuse recorded resolution": records how you resolved a conflict and replays the resolution when the same conflict appears again (long-lived topic branches, repeated rebases). Turn on with `rerere.enabled=true`; `rerere.autoUpdate` also stages the result. [https://git-scm.com/docs/git-rerere#_description] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-rerereenabled] [https://git-scm.com/book/en/v2/Git-Tools-Rerere]
- Flags: `git rerere status`, `diff`, `forget <path>` (drop a bad recorded resolution), `gc`. [https://git-scm.com/docs/git-rerere#_commands]
- Use: `git config --global rerere.enabled true` before rebasing a long-running `feature/payments-v2` onto `main` every day.

#### `git range-diff`
- What: compares two versions of a commit series (for example before and after a rebase), pairing commits whose patches correspond. [https://git-scm.com/docs/git-range-diff#_description]
- Use: `git range-diff @{u} @{1} @` right after a rebase to show a reviewer what changed in a force-pushed PR. [https://git-scm.com/docs/git-range-diff#_examples]

#### History rewrites with `git filter-repo` (and why not `git filter-branch`)
- What: `git filter-repo` is a separate tool (a single Python script, needs Git >= 2.36 and Python >= 3.6) for rewriting whole-repository history: removing files or strings, changing paths, mailmaps. The `git filter-branch` man page itself warns that filter-branch has "a plethora of pitfalls", "abysmal performance", is not recommended, and points to git filter-repo. [https://github.com/newren/git-filter-repo#prerequisites] [https://git-scm.com/docs/git-filter-branch#_warning]
- Flags: `--path <p> --invert-paths` (remove a file everywhere), `--replace-text <file>` (replace strings, default replacement `***REMOVED***`, supports `regex:` and `glob:`), `--strip-blobs-bigger-than 10M`, `--sensitive-data-removal`/`--sdr` (fetches all refs and reports first changed commits and orphaned LFS objects), `--force` (skip the fresh-clone safety check; filter-repo aborts by default if the repo is not a fresh clone). It writes `.git/filter-repo/commit-map` (old to new hashes). [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt]
- Sensitive data procedure (from the filter-repo manual): revoke and rotate the credential first, since that may solve the problem without a rewrite; tell others to stop pushing; rewrite in a fresh clone; verify with `git log -S"<secret>" --all -p`; force-push all refs (`git push --force --mirror origin`), knowing forges block some refs (`refs/pull/*`) and need their own cleanup and GC; get every other clone cleaned or re-cloned, or the old history comes back on the next `pull && push`. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] (section "Sensitive Data Removals")
- Use: `git clone --mirror git@github.com:acme/payments-api.git && cd payments-api.git && git filter-repo --sensitive-data-removal --replace-text ../secrets.txt`

#### Signed commits and tags (GPG and SSH signing)
- What: Git can sign commits, tags and pushes. `gpg.format` selects the backend: `openpgp` (default), `x509` (gpgsm), or `ssh` (ssh-keygen). SSH signing arrived in Git 2.34 (the notes warn that OpenSSH 8.7's ssh-keygen is broken for it; use 8.8+). [https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgformat] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc] [https://git-scm.com/book/en/v2/Git-Tools-Signing-Your-Work]
- Config: `user.signingKey` (a GPG key id, or with `gpg.format=ssh` a path to the SSH key or `key::<public key>`); `commit.gpgSign=true` and `tag.gpgSign=true` to sign by default; `gpg.ssh.allowedSignersFile` lists trusted principals and keys, and without it SSH verification fails because SSH has no trust model of its own. [https://git-scm.com/docs/git-config#Documentation/git-config.txt-usersigningKey] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgsshallowedSignersFile] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-commitgpgSign]
- Commands: `git commit -S`, `git tag -s`, `git verify-commit <c>`, `git verify-tag <t>`, `git log --show-signature`, `git log --format='%h %G? %GS'` (`%G?` is G good, B bad, U unknown validity, N none, E cannot check, and more). [https://git-scm.com/docs/git-verify-commit] [https://git-scm.com/docs/git-log#Documentation/git-log.txt---show-signature] [https://git-scm.com/docs/git-log#_pretty_formats]
- Use: `git config gpg.format ssh && git config user.signingKey ~/.ssh/id_ed25519.pub && git config gpg.ssh.allowedSignersFile ~/.config/git/allowed_signers && git commit -S -m "Rotate DB creds" && git verify-commit HEAD`

#### Hooks (client side and server side, `core.hooksPath`)
- What: executable programs in `$GIT_DIR/hooks` (or the directory named by `core.hooksPath`) that Git runs at fixed points; non-executable files are ignored. Hooks are not cloned, so a team shares them via a tracked directory plus `core.hooksPath`, or enforces them on the server. [https://git-scm.com/docs/githooks#_description] [https://git-scm.com/book/en/v2/Customizing-Git-Git-Hooks]
- Client side: `pre-commit` (no arguments; non-zero exit aborts the commit; bypassed by `--no-verify`); `commit-msg` (one argument, the message file; may edit it or reject; bypassed by `--no-verify`); `pre-push` (arguments: remote name and URL; stdin lines `<local-ref> <local-oid> <remote-ref> <remote-oid>`; non-zero exit stops the push). [https://git-scm.com/docs/githooks#_pre_commit] [https://git-scm.com/docs/githooks#_commit_msg] [https://git-scm.com/docs/githooks#_pre_push]
- Server side (run by `git receive-pack`, in `$GIT_DIR`, cannot be skipped by the pusher): `pre-receive` (once per push, stdin `<old-oid> <new-oid> <ref-name>` per ref, non-zero rejects the whole push); `update` (once per ref with three arguments, non-zero rejects that ref only); `post-receive` (after the refs are updated, cannot change the outcome; use it for notifications and deploy triggers). [https://git-scm.com/docs/githooks#pre-receive] [https://git-scm.com/docs/githooks#update] [https://git-scm.com/docs/githooks#post-receive] [https://git-scm.com/book/en/v2/Customizing-Git-An-Example-Git-Enforced-Policy]
- Newer: hooks can be defined in config files (possibly centrally) with several per event since Git 2.54, and run in parallel since 2.55. [https://github.com/git/git/blob/master/Documentation/RelNotes/2.54.0.adoc] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.55.0.adoc]
- Use: `git config core.hooksPath .githooks` with a tracked `.githooks/commit-msg` that rejects messages without a `JIRA-123:` prefix; a `pre-receive` on the server that rejects any push whose new commits contain `AKIA[0-9A-Z]{16}`.

#### Large-repo performance: `git maintenance`, `commit-graph`, `multi-pack-index`, fsmonitor, untracked cache, `scalar`, `gc`, `repack` (LFS as a mention)
- `git maintenance`: runs tasks (`commit-graph`, `prefetch`, `gc`, `loose-objects`, `incremental-repack`, `pack-refs`, `reflog-expire`, `rerere-gc`, `worktree-prune`). `git maintenance start` registers the repo and schedules hourly `git maintenance run --scheduled` via cron, systemd timers, launchctl or schtasks; `register` sets the `incremental` strategy (`gc` disabled, `commit-graph` and `prefetch` hourly, `loose-objects` and `incremental-repack` daily) and disables foreground auto-maintenance. [https://git-scm.com/docs/git-maintenance#_subcommands] [https://git-scm.com/docs/git-maintenance#_tasks]
- `git commit-graph write --reachable --changed-paths`: a serialized commit graph (with changed-path Bloom filters) that speeds up history walks and `git log -- <path>`. [https://git-scm.com/docs/git-commit-graph] [https://git-scm.com/docs/scalar#_recommended_config_values]
- `git multi-pack-index write` (MIDX): one index over many packfiles, so object lookup does not scan every pack; used by the `incremental-repack` task. [https://git-scm.com/docs/git-multi-pack-index] [https://git-scm.com/docs/git-maintenance#_tasks]
- fsmonitor: `core.fsmonitor=true` uses the built-in daemon (`git fsmonitor--daemon`, first in Git 2.36) to avoid scanning the whole tree on `git status`; the config docs list Windows and macOS, and the 2.55 release notes add Linux. `core.untrackedCache=true` caches untracked-file scans (check mtime works first); `feature.manyFiles=true` turns on a bundle of such defaults. [https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor] [https://git-scm.com/docs/git-fsmonitor--daemon] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.55.0.adoc] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-coreuntrackedCache] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-featuremanyFiles]
- `scalar`: part of core Git since 2.38 (from Microsoft). `scalar clone` clones commits and trees only (blobs on demand), enables sparse-checkout with only top-level files, puts the worktree in `<enlistment>/src`, sets recommended config and starts background maintenance; `scalar register` does the same for an existing clone. [https://git-scm.com/docs/scalar#_description] [https://git-scm.com/docs/scalar#_clone] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.38.0.adoc]
- `git gc`: housekeeping (pack objects, prune unreachable objects past expiry, pack refs, expire reflogs, update commit-graph); runs automatically via `gc.auto`. `git repack -a -d` packs everything into one pack and drops redundant packs; `-b` writes a bitmap index; `--geometric`/`--write-midx` for incremental layouts. [https://git-scm.com/docs/git-gc#_description] [https://git-scm.com/docs/git-repack#_options]
- Git LFS (mention only): replaces large files with pointer files via a filter driver and stores the content on an LFS server. It is a separate project, not part of Git. [https://git-lfs.com] [unverified: not checked against the listed primary sources]
- Use: `scalar clone https://github.com/acme/monorepo.git` for a developer laptop; on a build agent with a persistent clone: `git maintenance start` plus `git config core.fsmonitor true && git config core.untrackedCache true`.

#### Plumbing for scripts and `check.sh`: `rev-parse`, `rev-list`, `merge-base`, `cat-file`, `ls-files`, `ls-tree`, `for-each-ref`
- `git rev-parse`: `--verify -q <ref>^{commit}` resolves a ref to a full hash or fails; `--abbrev-ref HEAD` prints the current branch; `--show-toplevel`, `--is-inside-work-tree`, `--is-shallow-repository`, `--git-path <p>`. [https://git-scm.com/docs/git-rev-parse#_options]
- `git rev-list`: `--count A..B` (commits in B not in A), `--all`, `--objects`, `--parents`, `--max-parents=1`/`--min-parents=2` (no merges / only merges). [https://git-scm.com/docs/git-rev-list#_description] [https://git-scm.com/docs/git-rev-list#Documentation/git-rev-list.txt---count]
- `git merge-base --is-ancestor A B`: exit 0 if A is an ancestor of B, 1 if not, other non-zero on error; `--fork-point`. [https://git-scm.com/docs/git-merge-base#_options]
- `git cat-file`: `-t` (type), `-p` (pretty-print), `-e` (exists, exit status only), `--batch-check`, `--batch-all-objects`. [https://git-scm.com/docs/git-cat-file#_options]
- `git ls-files`: `--stage` (mode, blob, stage number), `--unmerged`, `--others --exclude-standard`, `--error-unmatch`; `git ls-tree -r --name-only <tree>`. [https://git-scm.com/docs/git-ls-files#_options] [https://git-scm.com/docs/git-ls-tree#_options]
- `git for-each-ref --format='%(refname:short) %(objectname)' refs/heads`, with `--contains`, `--merged`, `--points-at`, `--sort`. [https://git-scm.com/docs/git-for-each-ref#_options]
- Use (in a check): `git merge-base --is-ancestor "$FIX" release/2.4 && test "$(git rev-list --count main..release/2.4)" -eq 1`.

#### `git bundle` and `git notes`
- `git bundle`: packs objects and refs into a file for offline transfer or backup; you can clone and fetch from a bundle but not push into one. `create <file> <rev-list-args>` (e.g. `--all`), `verify`, `list-heads`. [https://git-scm.com/docs/git-bundle#_description] [https://git-scm.com/book/en/v2/Git-Tools-Bundling]
- Use: `git bundle create /mnt/usb/payments-api.bundle --all && git bundle verify /mnt/usb/payments-api.bundle` to move a repo into an air-gapped network; `git clone payments-api.bundle`.
- `git notes`: attaches extra text to objects without changing them (so hashes stay the same), stored in `refs/notes/commits` by default; shown by `git log`; notes refs are not pushed unless you push them explicitly. [https://git-scm.com/docs/git-notes#_description] [unverified: "not pushed by default" is inferred from refspec defaults, not stated on the notes page]
- Use: `git notes --ref=deploys add -m "deployed to prod 2026-12-12 14:03 UTC" v2.4.0^{commit} && git push origin refs/notes/deploys`

## Part 2: Interview Questions

### Beginner

Format per Interview Question (mirrors `tracks/docker/interview/*.md`): Level, where it was asked ("Asked in", or "Adapted from" when a definition question was turned into a scenario), the scenario prompt, Key points (each with its primary source), and one Follow-up with a short answer. All "Asked in" pages were fetched on 2026-12-13 and the question or a close variant was found on the page.

#### B1. You made three commits on local `main` that belonged on a feature branch. Nothing is pushed yet. Fix it.
- Level: Beginner
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q25 "You committed to the wrong branch. How do you move the commit?")
- Key points:
  - A branch is only a movable pointer to a commit, so "moving commits" is really creating a ref at the current tip and moving `main` back. [https://git-scm.com/book/en/v2/Git-Branching-Branches-in-a-Nutshell]
  - `git branch feature/x` (or `git switch -c`) at the current tip keeps the three commits on the new branch. [https://git-scm.com/docs/git-branch#_description]
  - `git reset --hard origin/main` (or `HEAD~3`) on `main` moves it back; safe here because nothing was pushed. [https://git-scm.com/docs/git-reset#_options]
  - If the commits should go onto an existing branch instead, `git cherry-pick` them there, then reset `main`. [https://git-scm.com/docs/git-cherry-pick#_description]
  - Before any `--hard`, check `git status` for uncommitted work, which `--hard` discards. [https://git-scm.com/docs/git-reset#_options]
- Follow-up: What if you had already pushed `main`? Then you cannot quietly reset a shared branch: revert the commits on `main` (or get agreement for a lease-protected force push) and cherry-pick them onto the feature branch. [https://git-scm.com/docs/git-revert#_description]

#### B2. You committed `config/.env` with local credentials and only then noticed it should have been ignored. Not pushed yet.
- Level: Beginner
- Asked in: https://www.git-tower.com/learn/git/faq/git-interview-questions ("You committed a file and only later noticed that it actually should have been 'ignored'. How can you solve this?")
- Key points:
  - `.gitignore` only affects untracked files; adding a pattern does not stop tracking a file that is already committed. [https://git-scm.com/docs/gitignore#_description]
  - `git rm --cached config/.env` removes it from the index but keeps it on disk; then add the pattern and commit. [https://git-scm.com/docs/git-rm#Documentation/git-rm.txt---cached]
  - Because it is unpushed, `git commit --amend` (if it was the last commit) or `git rebase -i` removes it from local history entirely. [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---amend] [https://git-scm.com/docs/git-rebase#_interactive_mode]
  - `git check-ignore -v config/.env` proves the new rule matches. [https://git-scm.com/docs/git-check-ignore]
  - If it contains real credentials and it had been pushed, removing it in a new commit is not enough; that is a history rewrite plus rotation (see S2). [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt]
- Follow-up: How do you make sure nobody commits `.env` again? A tracked `.gitignore` entry, plus a `pre-commit` hook or a server-side `pre-receive` check, because client hooks can be skipped with `--no-verify`. [https://git-scm.com/docs/githooks#_pre_commit] [https://git-scm.com/docs/githooks#pre-receive]

#### B3. Your last local commit has a typo in the message and is missing one file.
- Level: Beginner
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q17 "How do you undo the last commit?"); https://github.blog/open-source/git/how-to-undo-almost-anything-with-git/ ("Fix the last commit message")
- Key points:
  - `git add missing.yaml && git commit --amend` replaces the tip commit with a new one containing the file and lets you fix the message. [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---amend]
  - Amend creates a new commit with a new hash; the old one stays reachable through the reflog. [https://git-scm.com/docs/git-reflog#_description]
  - To undo the commit but keep its changes: `git reset --soft HEAD~1` (changes stay staged) or `--mixed` (unstaged). [https://git-scm.com/docs/git-reset#_options]
  - Only amend unpushed commits; after a push, amending means a force push that rewrites shared history. [https://git-scm.com/book/en/v2/Git-Basics-Undoing-Things]
- Follow-up: How do you fix a commit three commits back? `git commit --fixup=<sha>` then `git rebase -i --autosquash <sha>~1`, or mark it `edit`/`reword` in an interactive rebase. [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---fixupamendrewordcommit] [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash]

#### B4. A commit you pushed to the shared `main` an hour ago broke the build. Teammates have already pulled. Undo it.
- Level: Beginner
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q22 and Q29 "How do you undo a commit that is already pushed and shared with the team?"); https://www.git-tower.com/learn/git/faq/git-interview-questions; https://github.blog/open-source/git/how-to-undo-almost-anything-with-git/ ("Undo a 'public' change")
- Key points:
  - `git revert <sha>` creates a new commit that undoes the change, without rewriting history, so it is the safe choice on a shared branch. [https://git-scm.com/docs/git-revert#_description]
  - `git reset` plus force push rewrites history others have pulled, and their next push can reintroduce the commit or they must recover by hand. [https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril]
  - Several commits: `git revert --no-commit A^..B` then one commit, or revert each. [https://git-scm.com/docs/git-revert#_options]
  - If the bad commit is a merge, `git revert -m 1 <merge>`. [https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number]
  - Push normally; the remote accepts it because it is a fast-forward. [https://git-scm.com/docs/git-push#_note_about_fast_forwards]
- Follow-up: The fix is ready next day. Do you revert the revert or cherry-pick the original? Either restores the change; reverting the revert is explicit in history, then add the fix on top. [https://git-scm.com/docs/howto/revert-a-faulty-merge]

#### B5. You merge `feature/rate-limit` into `main` and Git stops with a conflict in `nginx.conf`. Walk through resolving it.
- Level: Beginner
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q11 "How do you resolve a merge conflict?"); https://github.com/bregman-arie/devops-exercises/blob/master/topics/git/README.md ("How to resolve git merge conflicts?"); https://www.adaface.com/blog/git-interview-questions
- Key points:
  - `git status` lists unmerged paths; the file holds `<<<<<<<`, `=======`, `>>>>>>>` markers (`merge.conflictStyle=diff3`/`zdiff3` also shows the base). [https://git-scm.com/docs/git-merge#_how_conflicts_are_presented]
  - Edit to the correct result, `git add` the file to mark it resolved, then `git commit` (or `git merge --continue`). [https://git-scm.com/docs/git-merge#_how_to_resolve_conflicts]
  - `git checkout --ours`/`--theirs <path>` takes one side wholesale; `git diff` during a conflict shows a combined diff. [https://git-scm.com/docs/git-checkout#_options] [https://git-scm.com/docs/git-merge#_how_to_resolve_conflicts]
  - `git merge --abort` returns to the pre-merge state if you need to stop. [https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---abort]
  - Run the tests (or `nginx -t`) before committing: a textually clean result can still be wrong. [https://git-scm.com/docs/git-merge#_merge_strategies] (note on reverted changes and three-way merge)
- Follow-up: How do you see what each side changed? `git log --merge -p <path>` shows commits touching the conflicted file on both sides. [https://git-scm.com/docs/git-log#Documentation/git-log.txt---merge]

#### B6. `git push` is rejected and `git status` says your branch and `origin/main` "have diverged, 2 and 3 different commits each". Synchronise.
- Level: Beginner
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q15 "Git says 'your branch is ahead by X commits, behind by Y commits.' What does this actually mean, and how do you synchronize?"); adapted from https://kodekloud.com/blog/git-interview-questions/ (Q7 fetch vs pull)
- Key points:
  - The remote refuses non-fast-forward updates; your 2 commits and their 3 share a merge base but neither contains the other. [https://git-scm.com/docs/git-push#_note_about_fast_forwards]
  - `git fetch` first, then inspect: `git log --oneline --graph HEAD...origin/main` or `git rev-list --left-right --count HEAD...origin/main`. [https://git-scm.com/docs/git-fetch#_description] [https://git-scm.com/docs/git-rev-list#_description]
  - Integrate with `git pull --rebase` (linear, rewrites only your unpushed commits) or `git pull --no-rebase` (merge commit); current Git defaults to `--ff-only`, which refuses. [https://git-scm.com/docs/git-pull#_description]
  - Never "fix" it with `git push --force` on a shared branch: it would delete the teammates' 3 commits. [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force]
- Follow-up: Which do you set as the team default and why? Often `pull.rebase=true` for personal topic branches to avoid noise merges, while shared integration branches only fast-forward. [https://git-scm.com/docs/git-config#Documentation/git-config.txt-pullrebase]

#### B7. You are halfway through a change when an incident needs a one-line fix on `release/2.4`. Your work is not ready to commit.
- Level: Beginner
- Asked in: adapted from https://kodekloud.com/blog/git-interview-questions/ (Q14 "What is git stash and when do you use it?"); https://www.git-tower.com/learn/git/faq/git-interview-questions ("What is the 'Stash' in Git? In what situations can it be helpful?")
- Key points:
  - `git stash push -u -m "wip"` saves tracked changes and, with `-u`, untracked files, leaving a clean tree. [https://git-scm.com/docs/git-stash#_options]
  - Switch, fix, commit, push, switch back with `git switch -`, then `git stash pop` (applies and drops) or `apply` (keeps the entry). [https://git-scm.com/docs/git-stash#_commands]
  - `pop` can conflict; on conflict the entry is kept so nothing is lost. [https://git-scm.com/docs/git-stash#_commands]
  - Alternative without touching your tree: `git worktree add ../hotfix release/2.4`. [https://git-scm.com/docs/git-worktree#_description]
  - A dropped stash can still be found with `git fsck` until it is garbage-collected. [https://git-scm.com/docs/git-stash#_examples]
- Follow-up: Why are untracked files a trap with plain `git stash`? Without `-u` they stay in the working tree and follow you to the other branch. [https://git-scm.com/docs/git-stash#_options]

#### B8. You checked out tag `v2.3.0` to debug, made two commits, and Git says "HEAD detached". Keep the commits.
- Level: Beginner
- Asked in: https://www.git-tower.com/learn/git/faq/git-interview-questions ("What is a 'detached HEAD' in Git? Why is it considered a 'dangerous' state?"); https://kodekloud.com/blog/git-interview-questions/ (Q21)
- Key points:
  - Detached HEAD means `HEAD` points at a commit, not a branch; new commits are reachable only from `HEAD`. [https://git-scm.com/docs/git-checkout#_detached_head]
  - Before leaving, `git switch -c debug/v2.3.0` (or `git branch <name>`) gives them a branch. [https://git-scm.com/docs/git-switch#_options]
  - If you already switched away, the commits are still in `git reflog` (`HEAD@{n}`) and can be branched from there. [https://git-scm.com/docs/git-reflog#_description]
  - Unreferenced commits become eligible for pruning once their reflog entries expire. [https://git-scm.com/docs/git-gc#_description] [https://git-scm.com/docs/git-reflog#_options_for_expire]
- Follow-up: Why use `git switch --detach` on purpose? For throwaway inspection (bisect, CI builds of a tag), where no branch should move. [https://git-scm.com/docs/git-switch#_options]

### Intermediate

#### I1. You ran `git reset --hard HEAD~5` on your feature branch and lost a day of commits (and one file you had only staged). Recover.
- Level: Intermediate
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q27 "You ran git reset --hard and lost commits. How do you get them back?"); https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q13)
- Key points:
  - The commits still exist; `git reflog` (or `git reflog show feature/x`) lists where the branch and `HEAD` pointed before the reset. [https://git-scm.com/docs/git-reflog#_description]
  - `git reset --hard HEAD@{1}` (or `ORIG_HEAD`, which reset saves) moves the branch back to the original hash; or `git branch rescue <sha>`. [https://git-scm.com/docs/gitrevisions#_specifying_revisions] [https://git-scm.com/docs/git-reset#_examples]
  - Staged-but-uncommitted content was written as blobs; `git fsck --lost-found` writes dangling blobs to `.git/lost-found/other/`. Unstaged edits that were never added are gone. [https://git-scm.com/docs/git-fsck#_options]
  - Act before expiry: unreachable reflog entries default to 30 days, and `gc` can prune unreferenced objects afterwards. [https://git-scm.com/docs/git-reflog#_options_for_expire] [https://git-scm.com/docs/git-gc#_description]
  - Reflogs are local: a fresh clone or another machine does not have them. [https://git-scm.com/book/en/v2/Git-Tools-Revision-Selection#_git_reflog] ("reflog information is strictly local")
- Follow-up: How do you prove you got the original commits back, not lookalikes? Compare hashes: `git rev-parse feature/x` must equal the reflog's pre-reset hash. [https://git-scm.com/docs/git-rev-parse#_options]

#### I2. A teammate deleted `feature/billing` locally and on the remote with `git push origin --delete`. It had unmerged work. Bring it back.
- Level: Intermediate
- Asked in: https://www.git-tower.com/learn/git/faq/git-interview-questions ("You have accidentally deleted a branch. Is there any way to recover it and bring it back?"); https://hackr.io/blog/git-interview-questions (Q34 "How do you recover a deleted branch?")
- Key points:
  - Deleting a branch deletes the ref (and its own reflog), not the commits. [https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--d]
  - Find the tip in `HEAD`'s reflog, e.g. `git reflog | grep 'moving from feature/billing'`, or in anyone's `origin/feature/billing` remote-tracking ref if they have not fetched with `--prune` yet. [https://git-scm.com/docs/git-reflog#_description] [https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---prune]
  - Without reflog entries, `git fsck --lost-found` lists dangling commits to inspect with `git show`. [https://git-scm.com/docs/git-fsck#_options]
  - Recreate with `git branch feature/billing <sha>` and `git push -u origin feature/billing`. [https://git-scm.com/docs/git-branch#_description] [https://git-scm.com/docs/git-push#Documentation/git-push.txt---set-upstream]
  - `git branch -d` would have refused unmerged work; `-D` forces. [https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--D]
- Follow-up: How do you stop this on the server? Branch protection on the forge, or a server `update`/`pre-receive` hook that rejects deletes (new oid all zeros) of protected refs. [https://git-scm.com/docs/githooks#pre-receive]

#### I3. Your feature branch has 15 messy commits ("wip", "fix typo", "address review") and `main` moved on. Clean it up before the PR.
- Level: Intermediate
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q30 "Your feature branch has fifteen messy commits and is behind main. How do you clean it up before the PR?"); https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q5)
- Key points:
  - `git fetch && git rebase -i origin/main` replays the branch on the new base and opens the todo list. [https://git-scm.com/docs/git-rebase#_interactive_mode]
  - `squash`/`fixup` fold commits, `reword` fixes messages, `drop` removes, `edit` stops to amend or split. [https://git-scm.com/docs/git-rebase#_interactive_mode]
  - Going forward, `git commit --fixup=<sha>` plus `--autosquash` arranges this automatically. [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash]
  - Use `exec` lines (or `--exec "make test"`) so every rewritten commit still builds. [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---execcmd]
  - Publish with `git push --force-with-lease --force-if-includes`, only on a branch nobody else builds on. [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease] [https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril]
  - Show reviewers what changed with `git range-diff`. [https://git-scm.com/docs/git-range-diff#_description]
- Follow-up: Interactive rebase versus the forge's "squash and merge"? Squash-merge gives one commit per PR but loses the individual commits for bisect and cherry-pick; a curated series keeps logical steps. [https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---squash]

#### I4. `release/2.4` needs the fix for INC-4812 from `main`, but not the other 30 commits that landed on `main` since the release was cut.
- Level: Intermediate
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q3 "You need to deploy a hotfix but your current branch has experimental code. How do you extract just the stable changes?"); https://www.adaface.com/blog/git-interview-questions ("How would you use Git to implement a hotfix for a critical bug in production while a major feature is still in development?")
- Key points:
  - `git switch release/2.4 && git cherry-pick -x <fix-sha>` applies only that change as a new commit. [https://git-scm.com/docs/git-cherry-pick#_description]
  - `-x` records "(cherry picked from commit ...)" so the backport is traceable between public branches. [https://git-scm.com/docs/git-cherry-pick#_options]
  - A multi-commit fix: `git cherry-pick A^..B` (inclusive range); a fix that arrived as a merge: `-m 1`. [https://git-scm.com/docs/git-cherry-pick#_options] [https://git-scm.com/docs/gitrevisions#_specifying_ranges]
  - Verify scope: `git log --oneline origin/release/2.4..release/2.4` should show exactly one new commit, and `git diff` against the fix should be empty or explainable. [https://git-scm.com/docs/git-log#_description]
  - Better long-term flow: make the fix on the oldest supported branch and merge forward, so `git branch --contains` answers "where is this fix?" [https://git-scm.com/docs/git-branch#Documentation/git-branch.txt---containscommit] [https://git-scm.com/book/en/v2/Git-Branching-Branching-Workflows]
  - Tag the release with an annotated tag (`git tag -a v2.4.1`). [https://git-scm.com/docs/git-tag#_description]
- Follow-up: The cherry-pick conflicts because the code moved on `main`. What now? Resolve as in a merge, `git cherry-pick --continue`, and keep the `-x` line; if the change depends on earlier refactors, decide whether to backport them too or write a release-specific fix. [https://git-scm.com/docs/git-cherry-pick#_sequencer_subcommands]

#### I5. Yesterday's merge of `feature/new-checkout` into `main` caused a production outage. Back it out now, and plan how the fixed feature gets merged again later.
- Level: Intermediate
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q27 "you realize the wrong branch was merged to production. How do you revert while minimizing downtime?"); adapted from https://hackr.io/blog/git-interview-questions (Q39 "How do you revert an already-pushed bad commit?")
- Key points:
  - `git revert -m 1 <merge-sha>`: `-m 1` names the first parent (`main` before the merge) as mainline. [https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number]
  - This undoes the tree changes but not the history: Git still sees the branch's commits as merged. [https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number]
  - Re-merging the fixed branch later would bring only the new commits; to restore the original ones, revert the revert first (or rebase the feature to new commits). [https://git-scm.com/docs/howto/revert-a-faulty-merge]
  - Do not `reset` and force-push `main`: everyone has pulled it. [https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril]
  - If later commits touched the same code the revert can conflict; resolve it, then `git revert --continue` (or `--abort`). [https://git-scm.com/docs/git-revert#_sequencer_subcommands]
- Follow-up: How do you identify parent 1 versus parent 2? `git show --format=%P <merge>` or `git log -1 --format='%P'`; the first listed is the branch you were on when merging. [https://git-scm.com/docs/git-log#_pretty_formats]

#### I6. CI on `main` went red some time in the last 200 commits and nobody knows which commit did it. Find it fast.
- Level: Intermediate
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q8 "Your CI/CD pipeline fails after a merge... How do you identify which specific commit introduced the bug?"); https://hackr.io/blog/git-interview-questions (Q41); https://www.geeksforgeeks.org/git/git-interview-questions-and-answers/ (Q71 "How do you perform a Git bisect to find the commit that introduced a bug?")
- Key points:
  - `git bisect start <bad> <good>` binary-searches: about log2(200), so 8 steps. [https://git-scm.com/docs/git-bisect#_description]
  - `git bisect run ./ci-test.sh` automates it: exit 0 good, 1 to 127 (not 125) bad. [https://git-scm.com/docs/git-bisect#_bisect_run]
  - Exit 125 (or `git bisect skip`) for commits that cannot be tested, e.g. a broken build unrelated to the bug. [https://git-scm.com/docs/git-bisect#_bisect_skip]
  - `--first-parent` bisects only merges on `main`, which finds the PR rather than a commit inside it. [https://git-scm.com/docs/git-bisect#_options]
  - `git bisect log` records the session; `git bisect reset` returns you to where you started. [https://git-scm.com/docs/git-bisect#_bisect_log_and_bisect_replay] [https://git-scm.com/docs/git-bisect#_bisect_reset]
- Follow-up: Why do squash-merged or non-building commits hurt bisect? Bisect can only blame a whole commit; large squashed commits give a coarse answer and broken intermediate commits force skips. [https://git-scm.com/docs/git-bisect#_bisect_skip]

#### I7. A timeout value in `app/http/client.go` is wrong. The file was renamed last year and the whole repo was reformatted by `gofmt` in one commit. Find who introduced the value and why.
- Level: Intermediate
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q18 "find which commit introduced a specific line of code ... but the file has been moved/renamed"); https://www.adaface.com/blog/git-interview-questions ("How would you use Git to find out who last modified a particular line of code?")
- Key points:
  - `git blame -w -C -L 40,60 app/http/client.go`: `-w` ignores whitespace, `-C` follows lines moved or copied from other files. [https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--w] [https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--Cnum]
  - List the reformat commit in `.git-blame-ignore-revs` and use `--ignore-revs-file` or `blame.ignoreRevsFile`. [https://git-scm.com/docs/git-blame#Documentation/git-blame.txt---ignore-revs-filefile]
  - `git log -S'30 * time.Second' --all` finds the commit that added or removed that string; `-G` for a regex. [https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring] [https://git-scm.com/docs/git-log#Documentation/git-log.txt-G]
  - `git log --follow -p -- app/http/client.go` walks the history across the rename; `git log -L` tracks a line range or function. [https://git-scm.com/docs/git-log#Documentation/git-log.txt---follow] [https://git-scm.com/docs/git-log#_examples]
  - `git show <sha>` gives the message and diff, which hopefully explain "why". [https://git-scm.com/docs/git-show#_description]
- Follow-up: Why is `-S` better than blame for a value that was later deleted? Blame only annotates lines that exist now; `-S` searches every commit's diff. [https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring]

#### I8. You rebased your shared feature branch and force-pushed; meanwhile a teammate pushed two commits to it. Now their push is rejected and your histories diverged. Recover without losing anything.
- Level: Intermediate
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q6 "You rebased your branch, then someone else pushed to the same branch. Now you have diverged histories. How do you recover?"); https://www.git-tower.com/learn/git/faq/git-interview-questions ("Why is it discouraged to use 'git push --force'?")
- Key points:
  - If your force push happened after theirs, their commits are gone from the remote; they still have them locally (and in their reflog). [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force] [https://git-scm.com/docs/git-reflog#_description]
  - The teammate should `git fetch` and `git rebase --onto origin/feature <old-base> feature` (or `git pull --rebase`, which detects that the upstream was rebased since the last fetch and avoids rebasing non-local changes). [https://git-scm.com/docs/git-rebase#_recovering_from_upstream_rebase] [https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---rebasetruemergesfalseinteractive]
  - `git merge-base --fork-point` finds the old base from the reflog. [https://git-scm.com/docs/git-merge-base#_options]
  - Prevention: `--force-with-lease` refuses if the remote moved since your last fetch, and `--force-if-includes` also catches the case where a background fetch updated your remote-tracking ref. [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease] [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes]
  - Best: do not rebase branches others build on; merge `main` into them instead. [https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril]
- Follow-up: Why is a bare `--force-with-lease` unsafe with an IDE that auto-fetches? The lease compares against your remote-tracking ref, which the background fetch has already updated, so it passes; add `--force-if-includes` or give an explicit expected value. [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease]

#### I9. You are reviewing a large PR and building another feature when a P1 bug needs a fix on `release/2.4`. Juggle all three without stashing or recloning.
- Level: Intermediate
- Asked in: https://www.adaface.com/blog/git-interview-questions ("How would you use Git to implement a hotfix for a critical bug in production while a major feature is still in development?"); https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q12 "You need to work on 3 urgent bugs simultaneously")
- Key points:
  - `git worktree add -b hotfix/p1 ../api-hotfix origin/release/2.4` creates a second working tree sharing the same object store and refs. [https://git-scm.com/docs/git-worktree#_description]
  - `git worktree add ../pr-1234 origin/pr-branch` (or `--detach`) for the review. [https://git-scm.com/docs/git-worktree#_commands]
  - The same branch cannot be checked out in two worktrees at once (switch refuses unless `--ignore-other-worktrees`). [https://git-scm.com/docs/git-switch#_options]
  - `git worktree list`, `remove`, and `prune` clean up; `lock` for a worktree on removable media. [https://git-scm.com/docs/git-worktree#_commands]
  - Cheaper than a second clone: no second download, and commits made in one worktree are visible in the others. [https://git-scm.com/docs/git-worktree#_description]
- Follow-up: What is shared between worktrees and what is not? Objects, refs and config are shared; `HEAD`, the index and some per-worktree refs are not. [https://git-scm.com/docs/git-worktree#_refs] [https://git-scm.com/docs/git-worktree#_details]

#### I10. The deploy script on a VM runs `git pull` in `/srv/app` and today failed with "Your local changes to the following files would be overwritten". Make deploys reliable.
- Level: Intermediate
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q19 "Your deployment script runs `git pull` but fails with 'would be overwritten' errors. How do you make it resilient?")
- Key points:
  - Someone edited tracked files on the host; `git status --porcelain` in the script detects drift before deploying. [https://git-scm.com/docs/git-status#Documentation/git-status.txt---porcelainversion]
  - Deploy an exact revision rather than "whatever pull merges": `git fetch origin && git checkout --detach <tag-or-sha>` (or `git reset --hard origin/main` on a host that must hold no local state). [https://git-scm.com/docs/git-fetch#_description] [https://git-scm.com/docs/git-switch#_options] [https://git-scm.com/docs/git-reset#_options]
  - If pulling, use `git pull --ff-only` so the host never creates merge commits. [https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---ff-only]
  - `git clean -ndx` shows untracked and ignored leftovers; `-fdx` removes them (keep runtime data outside the checkout). [https://git-scm.com/docs/git-clean#_options]
  - Config that differs per host belongs outside the repo or in an ignored file, not as local edits to tracked files. [https://git-scm.com/docs/gitignore#_description]
- Follow-up: Why is `git archive` of a tag, or a built artifact, often better than a checkout on the server? No `.git` on the host, nothing to drift, and the artifact is the exact tree of the tag. [https://git-scm.com/docs/git-archive#_description]

#### I11. The release job runs `git describe --always` to name the build and prints `3f2a9c1` instead of `v2.4.0`, even though `v2.4.0` was created on that commit.
- Level: Intermediate
- Adapted from: https://www.geeksforgeeks.org/git/git-interview-questions-and-answers/ (Q58 "What is the difference between a lightweight tag and an annotated tag?"); https://www.simplilearn.com/tutorials/git-tutorial/git-interview-questions ("What is the purpose of `git tag -a`?")
- Key points:
  - `git describe` uses only annotated tags by default; a lightweight tag (created without `-a`/`-s`/`-m`) is ignored unless `--tags` is given. [https://git-scm.com/docs/git-tag#_description] [https://git-scm.com/docs/git-describe#_options]
  - Annotated tags are full objects (tagger, date, message, optional signature) and are meant for releases. [https://git-scm.com/docs/git-tag#_description]
  - Tags are not pushed by plain `git push`: push them by name, or `--follow-tags` for annotated tags reachable from pushed commits. [https://git-scm.com/docs/git-push#Documentation/git-push.txt---follow-tags]
  - CI clones with `--depth 1` or without tags also break `describe`: fetch tags (`git fetch --tags`) and enough history (`--unshallow` or a larger depth). [https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---depthdepth] [https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---unshallow]
  - `git cat-file -t v2.4.0` prints `tag` for annotated and `commit` for lightweight. [https://git-scm.com/docs/git-cat-file#_options]
- Follow-up: Someone moved the `v2.4.0` tag to a different commit and force-pushed it. Why is that dangerous? Clients that already fetched the old tag keep it; Git does not silently update existing tags, so builds of "v2.4.0" now differ by machine. [https://git-scm.com/docs/git-tag#_on_re_tagging]

### Senior

#### S1. A junior engineer force-pushed an old local `main` over `origin/main`, wiping 12 commits from four people. Branch protection was off. Restore `main` without losing anything pushed since.
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q9 "A junior developer force-pushed to main, overwriting critical commits. How do you restore without losing recent valid work?"); https://www.git-tower.com/learn/git/faq/git-interview-questions ("Why is it discouraged to use 'git push --force'?")
- Key points:
  - The lost commits still exist in other clones: anyone who fetched before the push has the old tip in `origin/main` and in the reflog of `refs/remotes/origin/main` (`git reflog show origin/main`), so "forced update" lines in their fetch output point straight at it. [https://git-scm.com/docs/git-reflog#_description] [https://git-scm.com/docs/git-fetch#_output]
  - On the server, the old objects usually stay until GC prunes them; a self-hosted bare repo may also have a reflog if `core.logAllRefUpdates` is on (it is off by default in bare repos). [https://git-scm.com/docs/git-config#Documentation/git-config.txt-corelogAllRefUpdates] [https://git-scm.com/docs/git-gc#_description]
  - Rebuild: merge or rebase the commits pushed after the accident onto the recovered tip, check with `git merge-base --is-ancestor <old-tip> <candidate>`, then push the repaired `main` with `--force-with-lease=main:<current-bad-tip>` so nobody else's newer push is overwritten. [https://git-scm.com/docs/git-merge-base#_options] [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease]
  - Freeze pushes while repairing and tell people not to "fix" it by force-pushing their own copies. [https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril]
  - Prevention: forge branch protection, or server-side `receive.denyNonFastForwards` and a `pre-receive`/`update` hook that rejects non-fast-forward updates to `main`. [https://git-scm.com/docs/git-config#Documentation/git-config.txt-receivedenyNonFastForwards] [https://git-scm.com/docs/githooks#update]
  - Teach `--force-with-lease --force-if-includes` for the branches where force pushes are legitimate. [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes]
- Follow-up: How does an `update` hook tell that a push is a non-fast-forward? It receives old and new oids; if `git merge-base --is-ancestor <old> <new>` fails, the update would drop commits. [https://git-scm.com/docs/githooks#update] [https://git-scm.com/docs/git-merge-base#_options]

#### S2. An AWS access key was committed 40 commits ago on `main` and pushed. The repo is internal but mirrored to two other systems. What do you do, in order?
- Level: Senior
- Asked in: https://kodekloud.com/blog/git-interview-questions/ (Q26 "You accidentally committed a password. How do you remove it?"); https://www.adaface.com/blog/git-interview-questions ("How would you handle a situation where you accidentally committed sensitive information to a public repository?"); https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q2)
- Key points:
  - First revoke and rotate the key: anyone who cloned has it, and rotation may make a rewrite unnecessary. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] (section "Sensitive Data Removals")
  - A new commit that deletes the line does not help: the old commits still contain it; find every occurrence with `git log -S'AKIA...' --all -p`. [https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring]
  - Rewrite with `git filter-repo --sensitive-data-removal --replace-text expressions.txt` (or `--path <file> --invert-paths`) in a fresh clone; `git filter-branch` itself recommends filter-repo instead. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] [https://git-scm.com/docs/git-filter-branch#_warning]
  - Every commit from the first affected one onward gets a new hash, so tags, open PRs and other people's branches are all affected. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] (commit-map)
  - Coordinate: stop pushes, `git push --force --mirror` all refs, have the forge purge refs it protects (`refs/pull/*`) and run its GC, and make everyone re-clone or the old history comes back. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] (section "Sensitive Data Removals")
  - Prevent repeats: secret scanning in a server-side `pre-receive` hook (cannot be skipped) plus a client `pre-commit` hook for fast feedback. [https://git-scm.com/docs/githooks#pre-receive] [https://git-scm.com/docs/githooks#_pre_commit]
- Follow-up: When would you not rewrite history at all? When the key is rotated, the repo is widely cloned, and the cost of a coordinated rewrite outweighs the value of a dead credential sitting in history; the filter-repo manual explicitly notes rotation may resolve the problem. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt]

#### S3. The monorepo reached 20 GB. CI clones take 9 minutes per job and developers say `git status` takes seconds. Propose fixes for both.
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q16 "Your repo is 5GB and cloning takes 30 minutes. Daily operations are slow. What investigation steps and fixes do you propose?"); https://github.com/bregman-arie/devops-exercises/blob/master/topics/git/README.md ("A development team ... is using a monorepo ... running many git operations is taking a lot of time (like git status)"); https://github.blog/open-source/git/get-up-to-speed-with-partial-clone-and-shallow-clone/
- Key points:
  - Measure first: what is big (history, blobs, number of files)? `git count-objects -vH`, and `git rev-list --objects --all` with `git cat-file --batch-check` to find the largest blobs. [https://git-scm.com/docs/git-count-objects] [https://git-scm.com/docs/git-cat-file#_options]
  - CI: a job that builds once and deletes the checkout can use a shallow clone (`--depth 1`) or a treeless clone (`--filter=tree:0`); jobs that need history (`describe`, diffs against `main`) use a blobless clone (`--filter=blob:none`). [https://git-scm.com/docs/git-clone#_options] [https://github.blog/open-source/git/get-up-to-speed-with-partial-clone-and-shallow-clone/]
  - Add sparse-checkout (cone mode) so each job checks out only its service directories; better still, keep a persistent clone or cache on the runner and `fetch` instead of cloning. [https://git-scm.com/docs/git-sparse-checkout#_description]
  - Developers: `scalar clone` (blobless, sparse, background maintenance) or on existing clones `git maintenance start`, `core.fsmonitor=true`, `core.untrackedCache=true`, `feature.manyFiles`. [https://git-scm.com/docs/scalar#_description] [https://git-scm.com/docs/git-maintenance#_subcommands] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-featuremanyFiles]
  - Commit-graph with changed-path filters and multi-pack-index speed up history and object lookup. [https://git-scm.com/docs/git-commit-graph] [https://git-scm.com/docs/git-multi-pack-index]
  - If size comes from large binaries in history, moving them out (LFS, artifact store) needs a history rewrite with `git filter-repo --strip-blobs-bigger-than`; that is a coordinated, breaking change. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] (LFS itself: [unverified])
- Follow-up: Why does GitHub discourage shallow clones for developers? They limit which commands work and put extra load on later fetches; blobless clones are the recommended developer option. [https://github.blog/open-source/git/get-up-to-speed-with-partial-clone-and-shallow-clone/]

#### S4. Security wants every commit on `main` to reference a ticket and contain no secrets. Developers already have a `commit-msg` hook, but bad commits still arrive. Design enforcement.
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q29 and Q30 "A commit-msg hook enforces ticket numbers, but you need to make an urgent fix without a ticket. How do you bypass safely?"); https://www.git-tower.com/learn/git/faq/git-interview-questions ("How can you - with the help of Git - run a sanity check on new code before it is committed?"); https://www.geeksforgeeks.org/git/git-interview-questions-and-answers/ (Q57, Q69)
- Key points:
  - Client hooks are advisory: they are not cloned with the repo, and `pre-commit` and `commit-msg` are skipped by `--no-verify`. [https://git-scm.com/docs/githooks#_pre_commit] [https://git-scm.com/docs/githooks#_commit_msg] [https://git-scm.com/book/en/v2/Customizing-Git-Git-Hooks]
  - Share client hooks from a tracked directory with `core.hooksPath`, for fast local feedback. [https://git-scm.com/docs/githooks#_description]
  - Enforce on the server: `pre-receive` sees every `<old> <new> <ref>` of the push and can reject all of it; inspect the new commits with `git rev-list <old>..<new>` (all-zero old means a new ref). [https://git-scm.com/docs/githooks#pre-receive] [https://git-scm.com/book/en/v2/Customizing-Git-An-Example-Git-Enforced-Policy]
  - `update` runs per ref, so it can apply rules only to `refs/heads/main`. [https://git-scm.com/docs/githooks#update]
  - `post-receive` cannot reject; use it for notifications and CI triggers. [https://git-scm.com/docs/githooks#post-receive]
  - Bypass path for emergencies: an allowed trailer or an `INCIDENT-` prefix that the hook accepts and logs, not disabling the hook. [unverified: policy design, not a Git doc statement]
- Follow-up: On a hosted forge you cannot install `pre-receive`. What then? Use the forge's equivalents (required status checks, push rulesets, secret scanning) and run the same scripts in CI on every PR. [unverified: forge features are outside the Git primary sources]

#### S5. An auditor asks you to prove that the code running in production is exactly what was reviewed and built from `main`, and that nobody could have slipped in a commit under a colleague's name.
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q20 "You need to verify that the code being deployed matches exactly what was tested in the PR. How do you guarantee this with Git?")
- Key points:
  - A commit hash identifies the full tree and history, so deploy and record the full SHA (or a signed tag), never a moving branch name. [https://git-scm.com/book/en/v2/Git-Internals-Git-Objects]
  - Author and committer fields are just config (`user.name`, `user.email`) and can be set to anything; only a signature ties a commit to a key. [https://git-scm.com/docs/git-commit#_commit_information] [https://git-scm.com/book/en/v2/Git-Tools-Signing-Your-Work]
  - Sign commits and release tags with GPG or SSH keys (`gpg.format=ssh`, `user.signingKey`, `commit.gpgSign`); SSH signing exists since Git 2.34. [https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgformat] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc]
  - Verify in the pipeline: `git verify-tag v2.4.0` and `git verify-commit <sha>`; for SSH this needs `gpg.ssh.allowedSignersFile`, otherwise verification fails. [https://git-scm.com/docs/git-verify-commit] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgsshallowedSignersFile]
  - Audit history with `git log --format='%H %G? %GS' main` (G good, N none, B bad, E cannot check). [https://git-scm.com/docs/git-log#_pretty_formats]
  - `git merge --verify-signatures` refuses the merge unless the tip commit of the branch being merged is signed with a valid key (it checks the tip only, not every commit). [https://git-scm.com/docs/git-merge#_options]
- Follow-up: Squash or rebase merges on the forge create new commits: who signs them? The forge does (with its own key) or the result is unsigned, so policies often require signatures on the merged commits, not only on the developer's originals. [unverified: forge behaviour is outside the Git primary sources]

#### S6. `feature/payments-v2` has lived for three months, is hundreds of commits behind `main`, and touches the same files. It has to land this sprint. How do you integrate it safely?
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q1 "Your feature branch is 3 months behind main with hundreds of commits. You need to merge without breaking everything."); https://www.adaface.com/blog/git-interview-questions ("How do you approach merging a long-lived feature branch that has diverged significantly from the main branch?")
- Key points:
  - Integrate in steps, not one big bang: merge `main` into the branch regularly (or at milestones), each time with tests, so conflicts stay small. [https://git-scm.com/book/en/v2/Git-Branching-Branching-Workflows]
  - Turn on `rerere.enabled` so conflicts resolved once are replayed automatically on later merges or rebases. [https://git-scm.com/docs/git-rerere#_description] [https://git-scm.com/book/en/v2/Git-Tools-Rerere]
  - Prefer merge over rebase for a shared long-lived branch: rebasing hundreds of commits rewrites everyone's base and repeats conflicts per commit. [https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril]
  - Understand the conflict: `git log --merge`, `merge.conflictStyle=zdiff3` to see the base, `git diff <merge-base> main -- <file>` for what `main` changed. [https://git-scm.com/docs/git-log#Documentation/git-log.txt---merge] [https://git-scm.com/docs/git-merge#_how_conflicts_are_presented]
  - The default `ort` strategy handles renames; `-X ours`/`-X theirs` exist but blindly pick sides, so use them only for files with a clear owner. [https://git-scm.com/docs/git-merge#_merge_strategies]
  - Merge into `main` with `--no-ff` so the whole feature can be reverted with one `git revert -m 1`. [https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---no-ff] [https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number]
- Follow-up: A merge applied cleanly but the feature is broken. How? Three-way merge works on text, not semantics: e.g. one side renamed a function while the other added a call to the old name. Only tests catch that. [https://git-scm.com/docs/git-merge#_merge_strategies]

#### S7. A contractor pushed 60 commits to a shared repo with a personal email address. Legal wants the company address on them. What are your options?
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q21 "A contractor pushed commits with their personal email instead of company email. How do you rewrite the author for already-pushed commits?")
- Key points:
  - Non-destructive: a `.mailmap` file maps the old identity to the new one for `git log`, `shortlog` and `blame`, without changing any hash. [https://git-scm.com/docs/gitmailmap]
  - Rewriting means new hashes for every affected commit and its descendants: a coordinated force push, as for any history rewrite. [https://git-scm.com/book/en/v2/Git-Tools-Rewriting-History]
  - If a rewrite is required, `git filter-repo --mailmap my-mailmap` rewrites names and emails across all history; avoid `filter-branch --env-filter`, which its own docs advise against. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] [https://git-scm.com/docs/git-filter-branch#_warning]
  - Rewritten commits get new hashes, so their signatures are removed and signed tags become plain annotated tags. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] (section on fast-export limitations)
  - Prevent: per-directory identity with `includeIf "gitdir:~/work/"` in the global config, and a server hook that rejects unknown email domains. [https://git-scm.com/docs/git-config#_conditional_includes] [https://git-scm.com/docs/githooks#pre-receive]
- Follow-up: Which do you recommend here? `.mailmap`, unless there is a legal requirement for the stored objects to change, because it fixes what people see with zero disruption. [https://git-scm.com/docs/gitmailmap]

#### S8. `services/billing` in the monorepo must become its own repository, with its full history, for a team that is being spun out.
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q25 "You need to move a folder from a monorepo to its own repository while preserving history. What's the safest approach?")
- Key points:
  - Work in a fresh clone: `git filter-repo --subdirectory-filter services/billing` keeps only that directory's history and moves it to the root. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt]
  - filter-repo refuses to run outside a fresh clone unless `--force`, to protect local-only work. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] (section "FRESH CLONE SAFETY CHECK AND --FORCE")
  - Alternative that stays inside Git's contrib: `git subtree split -P services/billing -b billing-only`, which also lets you keep syncing in both directions. [https://github.com/git/git/blob/master/contrib/subtree/git-subtree.adoc]
  - `--subdirectory-filter <dir>` is defined as `--path <dir>/ --path-rename <dir>/:`, so it keeps only history under that path; code that lived elsewhere before being moved in needs its old paths added with more `--path` and `--path-rename` options. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt]
  - Push the result to a new remote; then remove the directory from the monorepo with a normal commit, not a rewrite. [https://git-scm.com/docs/git-rm#_description]
- Follow-up: Why not `git filter-branch --subdirectory-filter`? It works but is slow and has many pitfalls that its own man page warns about. [https://git-scm.com/docs/git-filter-branch#_warning]

#### S9. A teammate says "I updated the `libs/auth` submodule", but after `git pull` your build still uses the old code, and CI sometimes fails with "reference is not a tree". Explain and decide whether to keep submodules.
- Level: Senior
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q24 "Your project uses submodules. A teammate says 'I updated the submodule' but your local copy doesn't show changes. What's happening?"); https://www.git-tower.com/learn/git/faq/git-interview-questions ("What are Submodules in Git?")
- Key points:
  - The superproject records a gitlink: one exact submodule commit. `git pull` updates that pointer but does not move the submodule's checkout; run `git submodule update --init --recursive` (or set `submodule.recurse`). [https://git-scm.com/docs/gitsubmodules#_description] [https://git-scm.com/docs/git-submodule#_commands]
  - "Reference is not a tree" usually means the teammate committed the new gitlink but never pushed that commit in the submodule repository, so nobody else can fetch it. [unverified: error cause inferred, not stated in the docs]
  - `git push --recurse-submodules=check` (or `on-demand`) prevents pushing a superproject that points at unpushed submodule commits. [https://git-scm.com/docs/git-push#Documentation/git-push.txt---recurse-submodulescheckon-demandonlyno]
  - URL moved? `.gitmodules` changes need `git submodule sync`. [https://git-scm.com/docs/git-submodule#_commands]
  - Alternatives: `git subtree` (code copied into a normal directory, no extra steps for consumers, contrib tool) or a real package or artifact dependency; submodules suit pinning an independently released project. [https://github.com/git/git/blob/master/contrib/subtree/git-subtree.adoc] [https://git-scm.com/docs/gitsubmodules#_description]
- Follow-up: How do you make CI fast with submodules? `git clone --recurse-submodules --shallow-submodules` or `submodule update --depth 1 --jobs N`, and `--also-filter-submodules` with a partial clone. [https://git-scm.com/docs/git-clone#_options] [https://git-scm.com/docs/git-submodule#_commands]

#### S10. You are retiring the `1.x` maintenance branch: `main` must record it as merged, but none of its code should come in. Separately, a vendor-drop branch should win every conflict but keep your non-conflicting local patches. Which merge commands?
- Level: Senior
- Adapted from: https://github.com/bregman-arie/devops-exercises/blob/master/topics/git/README.md ("What merge strategies are you familiar with?", "Explain Git octopus merge")
- Key points:
  - Retire 1.x: `git merge -s ours release/1.x` creates a merge whose tree is exactly `main`, ignoring everything the other branch did; it is meant to supersede old side history. [https://git-scm.com/docs/git-merge#_merge_strategies]
  - Vendor drop: `git merge -X theirs vendor/2026-12` runs the normal `ort` merge and only resolves conflicting hunks in the vendor's favour; non-conflicting changes from both sides stay. [https://git-scm.com/docs/git-merge#_merge_strategies]
  - `-s ours` and `-X ours` are different things; there is no `-s theirs` strategy. [https://git-scm.com/docs/git-merge#_merge_strategies]
  - `ort` is the default for two heads (since 2.34; `recursive` is a synonym since 2.50); `octopus` is used for more than two heads and stops on conflicts that need manual work. [https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc] [https://git-scm.com/docs/git-merge#_merge_strategies]
  - `subtree` strategy (or `-X subtree=<path>`) when the other project is merged into a subdirectory. [https://git-scm.com/docs/git-merge#_merge_strategies]
- Follow-up: A change was made on both branches and later reverted on one. Why is it in the merge result? Three-way merge only compares the two tips and the merge base, not the individual commits, so the revert looks like "no change". [https://git-scm.com/docs/git-merge#_merge_strategies]

#### S11. You have three stacked PR branches (`api-1` -> `api-2` -> `api-3`). Review feedback changes a commit in `api-1`. Update the whole stack, and show reviewers what changed.
- Level: Senior
- Adapted from: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q12 "Do you create 3 branches from main, or branch from each other? How do you manage dependencies?"; Q11 "You can't squash because others have based work on your branch")
- Key points:
  - Fix the commit with `git commit --fixup=<sha>` on top of `api-3`, then `git rebase -i --autosquash --update-refs main` from `api-3`. [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---fixupamendrewordcommit] [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash]
  - `--update-refs` (Git 2.38+) moves `api-1` and `api-2` too, because they point at commits in the rebased range; branches checked out in another worktree are not updated. [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---update-refs] [https://github.com/git/git/blob/master/Documentation/RelNotes/2.38.0.adoc]
  - Without it you need `git rebase --onto` per branch, using each old base. [https://git-scm.com/docs/git-rebase#_transplanting_a_topic_branch_with_onto]
  - Push all three with `--force-with-lease --force-if-includes` (`git push --atomic` to update them together). [https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes] [https://git-scm.com/docs/git-push#Documentation/git-push.txt---atomic]
  - `git range-diff` per branch shows the reviewer the difference between old and new versions of the series. [https://git-scm.com/docs/git-range-diff#_description]
  - Set `rebase.updateRefs=true` to make it the default. [https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---update-refs]
- Follow-up: `api-1` gets squash-merged on the forge. How do you move `api-2`? `git rebase --onto main api-1 api-2`: replay only the commits after the old `api-1` onto `main`. [https://git-scm.com/docs/git-rebase#_transplanting_a_topic_branch_with_onto]

## Part 3: Lab ideas

Format per Lab, mapped onto `tracks/docker/labs/<id>/`: `lab.yaml` fields (`id`, `title`, `track: git`, `level`, `kind: lab | break-and-fix`, `editorFiles`, `hints`), the scenario for `lab.md`, the starting state built by `setup.sh`, what passing looks like, the `check.sh` criteria (each prints one `Result` JSON line, `{"id","title","pass","message"?,"file"?}`, using the same `r()` helper as `docker-fix-crash/check.sh`), and cheat paths the check must guard against. The Example App is not needed (`exampleApp: false`); a Git Lab needs only `git` (plus `python3` for filter-repo, `openssh-client` for SSH signing) in the sandbox.

Shared rules for every `setup.sh` (so hashes are stable and self-test can hard-code or recompute them):
- Run with `GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1` so host or image config (signing, hooks, `init.defaultBranch`) cannot leak in, and `git init -b main`. [https://git-scm.com/docs/git#_environment_variables] [https://git-scm.com/docs/git-init#Documentation/git-init.txt---initial-branchbranch-name]
- Export fixed `GIT_AUTHOR_NAME/EMAIL`, `GIT_COMMITTER_NAME/EMAIL`, and set `GIT_AUTHOR_DATE` and `GIT_COMMITTER_DATE` per commit from a counter (e.g. `@1767225600 +0000` plus 60 s per commit). Identical content, parents, identity and dates give identical hashes on every run. [https://git-scm.com/docs/git#_environment_variables] [https://git-scm.com/docs/git-commit#_date_formats] [https://git-scm.com/book/en/v2/Git-Internals-Git-Objects]
- Helper: `c(){ n=$((n+1)); export GIT_AUTHOR_DATE="@$((1767225600+n*60)) +0000" GIT_COMMITTER_DATE="$GIT_AUTHOR_DATE"; git commit -q "$@"; }`.
- A "remote" is a local bare repo (`git init --bare /srv/origin.git`), so pushes and fetches work offline. [https://git-scm.com/docs/git-init#Documentation/git-init.txt---bare]
- Expected hashes are known at authoring time (deterministic) and written into `check.sh` as constants, or `check.sh` rebuilds the reference commit in a temp dir with the same helper and compares. The Learner's own reflog and dates are never used for the expected value.
- Version floor: the Lab image's Git must be new enough for each Lab (noted per Lab); the host here has 2.43.

#### L1. `git-first-repo`: Start a repository the right way
- `level: beginner`, `kind: lab`, `editorFiles: [.gitignore, README.md]`
- Scenario: `/lab/payments-api` holds source files, an `app.log` and a `build/` directory, but no repository. Make it a Git repository on branch `main` with the identity `Dana Ops <dana@example.com>` set for this repository only, ignore logs and `build/`, and make at least two commits (one for `.gitignore`, one for the code).
- Starting state: plain files written by `setup.sh` (no `.git`).
- Passing: repo on `main`, local identity set, `.gitignore` effective, `app.log` and `build/` untracked, clean tree, two or more commits.
- check.sh:
  - `repo`: `git -C /lab/payments-api rev-parse --is-inside-work-tree` prints `true`, and `git symbolic-ref --short HEAD` = `main`. [https://git-scm.com/docs/git-rev-parse#_options] [https://git-scm.com/docs/git-symbolic-ref]
  - `identity`: `git config --local --get user.email` = `dana@example.com` (local scope, so `--global` does not count). [https://git-scm.com/docs/git-config#_commands]
  - `ignored`: `git check-ignore -q app.log build/x` succeeds, and `git ls-files --error-unmatch app.log` fails (never tracked). [https://git-scm.com/docs/git-check-ignore] [https://git-scm.com/docs/git-ls-files#_options]
  - `commits`: `git rev-list --count HEAD` >= 2 and `git log --format=%ae` contains only `dana@example.com`. [https://git-scm.com/docs/git-rev-list#Documentation/git-rev-list.txt---count]
  - `clean`: `git status --porcelain` is empty. [https://git-scm.com/docs/git-status#Documentation/git-status.txt---porcelainversion]
- Cheat paths: committing `app.log` then deleting it in a later commit (guard: `git log --all --format= --name-only | grep -x app.log` must be empty); setting the identity only through environment variables (guard: config check).

#### L2. `git-merge-conflict`: Finish a merge that stopped on a conflict
- `level: beginner`, `kind: break-and-fix`, `editorFiles: [nginx.conf]`
- Scenario: a merge of `feature/rate-limit` into `main` is in progress and stopped with a conflict in `nginx.conf`. `main` raised `worker_connections` to 2048; the feature added a `limit_req_zone` line next to it. Keep both changes and complete the merge.
- Starting state: `setup.sh` builds a base commit, one commit on each branch editing adjacent lines of `nginx.conf`, then runs `git merge feature/rate-limit || true`, leaving `MERGE_HEAD` and conflict markers.
- Passing: a merge commit with both parents, a file with both changes and no markers, nothing unmerged.
- check.sh:
  - `merged`: `git rev-parse -q --verify MERGE_HEAD` fails (merge concluded); `git rev-parse HEAD^1` = known `main` tip and `HEAD^2` = known feature tip. [https://git-scm.com/docs/gitrevisions#_specifying_revisions]
  - `resolved`: `git ls-files -u` is empty, and `git show HEAD:nginx.conf | grep -E '^(<<<<<<<|=======|>>>>>>>)'` finds nothing. [https://git-scm.com/docs/git-ls-files#_options] [https://git-scm.com/docs/git-merge#_how_conflicts_are_presented]
  - `content`: `git show HEAD:nginx.conf` contains `worker_connections 2048;` and the `limit_req_zone` line. [https://git-scm.com/docs/git-show#_description]
- Cheat paths: `git merge --abort` then a normal commit with the merged file (guard: `HEAD^2` must exist and be the feature tip); `git checkout --theirs` (guard: content check needs both changes); resolving in the working tree but never committing (guard: check `HEAD:` blob, not the working-tree file).

#### L3. `git-revert-pushed`: Undo a pushed commit without rewriting history
- `level: beginner`, `kind: break-and-fix`, `editorFiles: []`
- Scenario: commit "Bump timeout to 1s" on `main` was pushed to `origin` and teammates have pulled it. It broke production. Undo it in a way that is safe for everyone and push.
- Starting state: bare `/srv/origin.git`, clone in `/lab/api`, five deterministic commits with the bad one third, all pushed.
- Passing: `origin/main` still contains every original commit and has a new commit that restores the old `config.yaml`.
- check.sh:
  - `no-rewrite`: `git -C /srv/origin.git merge-base --is-ancestor <original-tip> main` (constant). [https://git-scm.com/docs/git-merge-base#_options]
  - `undone`: `git -C /srv/origin.git show main:config.yaml` equals the blob of the commit before the bad one (`git rev-parse main:config.yaml` = known blob id). [https://git-scm.com/docs/gitrevisions#_specifying_revisions]
  - `is-revert`: `git -C /srv/origin.git log -1 --format=%B main` contains `This reverts commit <bad-sha>` (what `git revert` writes). [https://git-scm.com/docs/git-revert#_description] [tested locally with Git 2.43: the default message ends with "This reverts commit <sha>."; the wording is not on the man page, so treat it as [unverified] across versions]
  - `pushed`: `git -C /lab/api rev-parse main` = `git -C /srv/origin.git rev-parse main`.
- Cheat paths: `reset --hard` plus `push --force` (guard: `no-rewrite`); editing `config.yaml` by hand in a new commit (guard: `is-revert`, or accept it and only warn, since the result is equivalent).

#### L4. `git-recover-branch`: Bring back a deleted branch with its original commits
- `level: intermediate`, `kind: break-and-fix`, `editorFiles: []`
- Scenario: `feature/billing` had three unmerged commits. Someone ran `git branch -D feature/billing` and the remote copy was deleted too. Restore the branch, locally and on `origin`, with the original commits.
- Starting state: deterministic commits on `main` and three on `feature/billing` (known tip hash), pushed to `/srv/origin.git`, then `git switch main`, `git branch -D feature/billing`, `git push origin --delete feature/billing`, and `git fetch --prune`. The reflog of `HEAD` still has "checkout: moving from feature/billing to main". [https://git-scm.com/docs/git-reflog#_description]
- Passing: `feature/billing` exists locally and on `origin` at the original tip hash.
- check.sh:
  - `local`: `git rev-parse -q --verify refs/heads/feature/billing` = `<TIP>` (constant). [https://git-scm.com/docs/git-rev-parse#_options]
  - `remote`: `git -C /srv/origin.git rev-parse -q --verify refs/heads/feature/billing` = `<TIP>`.
  - `upstream` (optional): `git rev-parse --abbrev-ref feature/billing@{upstream}` = `origin/feature/billing`. [https://git-scm.com/docs/gitrevisions#_specifying_revisions]
- Cheat paths: recreating the three commits by hand with the same messages and files gives different hashes (dates differ), and the hash check rejects it; that is the point of comparing hashes, not messages. A Learner who reproduces exact dates and identity would rebuild the identical object, which is indistinguishable and acceptable.

#### L5. `git-squash-branch`: Turn a messy branch into a reviewable series
- `level: intermediate`, `kind: lab`, `editorFiles: []`
- Scenario: `feature/rate-limit` has seven commits: "wip", "add limiter", "fix typo", "fixup! add limiter", "add tests", "oops", "address review". `main` gained two commits since. Rebase onto `main` and leave exactly two commits: "Add rate limiter" and "Add rate limiter tests", with the same final code.
- Starting state: deterministic commits; the branch's final tree is known (`<TREE>`); `main` advanced with non-conflicting changes so the expected final tree is `<EXPECTED_TREE>` (main's changes plus the feature's).
- Passing: two commits on top of the current `main`, final tree as expected, the right messages, no `fixup!`/`wip`.
- check.sh:
  - `on-main`: `git merge-base --is-ancestor main feature/rate-limit`. [https://git-scm.com/docs/git-merge-base#_options]
  - `two-commits`: `git rev-list --count main..feature/rate-limit` = 2 and `git rev-list --merges main..feature/rate-limit` is empty. [https://git-scm.com/docs/git-rev-list#_description]
  - `same-code`: `git rev-parse feature/rate-limit^{tree}` = `<EXPECTED_TREE>`. [https://git-scm.com/docs/gitrevisions#_specifying_revisions]
  - `messages`: `git log --reverse --format=%s main..feature/rate-limit` equals the two expected subjects. [https://git-scm.com/docs/git-log#_pretty_formats]
  - `split-right`: the first commit's tree has no `tests/` changes (`git diff --name-only main feature/rate-limit~1 -- tests/` is empty). [https://git-scm.com/docs/git-diff#_description]
- Cheat paths: `git reset --soft main` and two hand-made commits with the right content is a legitimate alternative and passes; merging `main` into the branch fails `two-commits`; a single squash commit fails `two-commits`.

#### L6. `git-cherry-pick-hotfix`: Backport one fix to a release branch
- `level: intermediate`, `kind: lab`, `editorFiles: []`
- Scenario: `release/2.4` was cut 30 commits ago. Commit "Fix null deref in refund handler" (`<FIX>`) on `main` must reach `release/2.4`, traceably, without the other 29 commits, and be pushed.
- Starting state: deterministic `main` with 30 commits after the branch point, one of them `<FIX>` touching only `refund.py`; `release/2.4` has one release-only commit; both pushed to `/srv/origin.git`.
- Passing: exactly one new commit on `release/2.4` with the same patch as `<FIX>` and a `(cherry picked from commit <FIX>)` line, pushed.
- check.sh:
  - `one-commit`: `git rev-list --count <OLD_RELEASE_TIP>..origin/release/2.4` = 1 (read from `/srv/origin.git`). [https://git-scm.com/docs/git-rev-list#Documentation/git-rev-list.txt---count]
  - `same-patch`: `git show <FIX> | git patch-id --stable` and the same for the new commit give the same patch id. [https://git-scm.com/docs/git-patch-id]
  - `traceable`: the new commit's message contains `(cherry picked from commit <FIX>)`, which `-x` adds. [https://git-scm.com/docs/git-cherry-pick#_options]
  - `no-extra`: `git merge-base --is-ancestor <FIX> release/2.4` fails (it was copied, not merged), and `git diff --name-only <OLD_RELEASE_TIP> release/2.4` lists only `refund.py`. [https://git-scm.com/docs/git-merge-base#_options]
- Cheat paths: merging `main` (guarded by `no-extra` and `one-commit`); applying the change by hand (passes `same-patch` if identical, fails `traceable` unless the line is typed; decide whether that is acceptable and say so in `solution.md`).

#### L7. `git-bisect-regression`: Find the commit that broke the test
- `level: intermediate`, `kind: lab`, `editorFiles: [answer.txt]`
- Scenario: `./test.sh` passes on tag `v1.0` and fails on `main`, 64 commits later. Find the first bad commit and write its full hash into `/lab/answer.txt`. Leave the repo on `main` when done.
- Starting state: deterministic history where every commit changes `calc.py`; commit 37 introduces an off-by-one that `test.sh` detects; three commits around it do not build (`test.sh` exits 125 on them, as a skip signal). The culprit's hash `<BAD>` is a constant.
- Passing: `answer.txt` names `<BAD>`, no bisect in progress, `HEAD` back on `main`.
- check.sh:
  - `answer`: `git rev-parse -q --verify "$(head -n1 answer.txt)^{commit}"` = `<BAD>` (accepts any unique abbreviation). [https://git-scm.com/docs/git-rev-parse#_options]
  - `reset`: `git bisect log` fails (no session) or `test ! -e "$(git rev-parse --git-path BISECT_START)"`, and `git symbolic-ref --short HEAD` = `main`. [https://git-scm.com/docs/git-bisect#_bisect_reset] [https://git-scm.com/docs/git-rev-parse#_options]
  - `clean`: `git status --porcelain` lists only `answer.txt` (untracked).
- Cheat paths: reading history with `git log -S` or `-G` to spot the off-by-one; make the bug hard to grep (every commit edits the same line's neighbourhood, and the bug is a changed constant also edited elsewhere). Naming the merge or a skipped commit fails `answer`. Self-test can run `git bisect run ./test.sh` as `solution.sh` to prove the Lab is solvable (exit codes: 0 good, 125 skip, 1 to 127 bad). [https://git-scm.com/docs/git-bisect#_bisect_run]

#### L8. `git-revert-merge-and-remerge`: Back out a bad merge, then land the fixed feature
- `level: senior`, `kind: break-and-fix`, `editorFiles: []`
- Scenario: merge `<M>` of `feature/checkout` into `main` broke production and is already pushed. Revert it on `main` and push. Then the team adds a fix commit to `feature/checkout` (setup has already done this). Get the feature, including its original commits and the fix, back into `main` and push.
- Starting state: `main` with merge `<M>` (`--no-ff`) of a feature with three commits adding `checkout.py`; `feature/checkout` has one more commit `<FIX>` after the merge; all pushed. Two unrelated commits on `main` after `<M>`.
- Passing: history not rewritten; a revert of `<M>` exists on `main`; the final `main` tree contains the full feature (original three commits' content plus `<FIX>`).
- check.sh:
  - `no-rewrite`: `git -C /srv/origin.git merge-base --is-ancestor <OLD_MAIN_TIP> main`. [https://git-scm.com/docs/git-merge-base#_options]
  - `reverted`: some commit in `<OLD_MAIN_TIP>..main` has a message containing `This reverts commit <M>` and its diff against its parent removes `checkout.py` content (`git diff --name-only <c>^ <c>` includes `checkout.py`). [https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number]
  - `fix-merged`: `git merge-base --is-ancestor <FIX> main`. [https://git-scm.com/docs/git-merge-base#_options]
  - `feature-complete`: `git show main:checkout.py` equals the blob at `<FIX>` (`git rev-parse main:checkout.py` = `git rev-parse <FIX>:checkout.py`). This fails if the Learner only merges the branch again, because after a reverted merge only commits made after it come in; the original three commits' changes are missing until the revert is reverted. [https://git-scm.com/docs/howto/revert-a-faulty-merge]
  - `pushed`: local `main` = origin `main`.
- Cheat paths: `reset --hard` and force push (guard: `no-rewrite`); copying `checkout.py` from the branch with `git checkout feature/checkout -- checkout.py` and committing passes `feature-complete` but fails `fix-merged`; decide in `solution.md` whether the content-only route is accepted. The expected route is `git revert -m 1 <M>`, push, then `git revert <revert-commit>` and `git merge feature/checkout`.

#### L9. `git-purge-secret`: Remove a leaked key from all history
- `level: senior`, `kind: break-and-fix`, `editorFiles: [replacements.txt]`
- Scenario: `config/settings.yaml` got `aws_secret_access_key: wJalr...EXAMPLEKEY` in commit 20 of 60; it is on `main`, on `release/1.0`, and in tag `v1.0`. The key is already rotated. Rewrite history so the string exists nowhere in the repository, keep everything else (60 commits, branches, tag), and push all refs to `/srv/origin.git`.
- Starting state: deterministic 60-commit history with the secret line added in commit 20 and changed to a `${AWS_SECRET}` reference in commit 45; `release/1.0` and annotated tag `v1.0` point at commits after 20; bare origin with everything pushed. The image includes `git-filter-repo` (needs Git >= 2.36 and Python >= 3.6). [https://github.com/newren/git-filter-repo#prerequisites]
- Passing: no object reachable or unreachable contains the secret, in the Learner's clone or in origin; same commit count and subjects; refs and tag preserved.
- check.sh (run for both `/lab/repo` and `/srv/origin.git`):
  - `no-secret-history`: `git log --all -S'wJalr' --format=%H` is empty. [https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring]
  - `no-secret-objects`: `git cat-file --batch-all-objects --batch | grep -c 'wJalr'` = 0 (covers unreachable objects and the reflog's old commits; the Learner must expire reflogs and prune, which filter-repo does by default in the rewritten clone, and on the bare origin `git reflog expire --expire=now --all && git gc --prune=now`). [https://git-scm.com/docs/git-cat-file#_options] [https://git-scm.com/docs/git-gc#_options] [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt]
  - `history-kept`: `git rev-list --count main` = 60, and `git log --format=%s main` equals the original subject list (constant file in check.sh). [https://git-scm.com/docs/git-rev-list#Documentation/git-rev-list.txt---count]
  - `refs-kept`: `release/1.0` exists; `git cat-file -t v1.0` = `tag` (annotated) and `v1.0^{commit}` has the original subject. [https://git-scm.com/docs/git-cat-file#_options]
  - `rewritten`: `git rev-parse main` differs from the original tip (proves a rewrite, not a forward commit that deletes the line).
- Hint material: filter-repo removes the `origin` remote on purpose and moves `refs/remotes/origin/*` to local branches; re-add `origin` before `git push --force --mirror`. [https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt] ("Why is my origin removed?")
- Cheat paths: deleting the line in a new commit (fails `no-secret-history`); re-initialising a fresh repo with one squashed commit (fails `history-kept`); rewriting only `main` (fails on `release/1.0` and `v1.0` via `--all` and `refs-kept`); cleaning the clone but not origin (check runs on both).

#### L10. `git-ssh-signed-commit`: Sign a release commit with an SSH key and make it verifiable
- `level: senior`, `kind: lab`, `editorFiles: [allowed_signers]`
- Scenario: release commits must be signed. Use the provided key `~/.ssh/release_ed25519` to sign the tip commit of `release/2.4` (its content must not change), configure Git so `git verify-commit` succeeds in this repo, and create a signed annotated tag `v2.4.1` on it.
- Starting state: deterministic repo; an ed25519 key pair generated by `setup.sh` with `ssh-keygen -t ed25519 -N '' -C release@example.com` (its public key fingerprint is read back by check.sh, not hard-coded); empty `/lab/allowed_signers`. Needs Git >= 2.34 and OpenSSH >= 8.8 (`ssh-keygen -Y` signing; 8.7 is broken for this per the 2.34 notes). [https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc]
- Passing: tip is signed by that key with the same tree as before; verification works from repo config; `v2.4.1` is a signed tag on it.
- check.sh:
  - `config`: `git config --get gpg.format` = `ssh`; `git config --get gpg.ssh.allowedSignersFile` points to a file containing the public key. [https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgformat] [https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgsshallowedSignersFile]
  - `signed`: `git verify-commit release/2.4` exits 0, and `git log -1 --format=%G? release/2.4` = `G`. [https://git-scm.com/docs/git-verify-commit] [https://git-scm.com/docs/git-log#_pretty_formats]
  - `right-key`: `git log -1 --format=%GK release/2.4` (prints `SHA256:...` for SSH) equals field 2 of `ssh-keygen -lf ~/.ssh/release_ed25519.pub`. The allowed-signers line format is `<principal> <public key>`, e.g. `release@example.com ssh-ed25519 AAAA...`. This whole flow (amend with `-S`, `verify-commit`, `%G?` = `G`, `%GK`, `tag -s`, `verify-tag`) was tested locally with Git 2.43 and OpenSSH 9.6. [https://git-scm.com/docs/git-log#_pretty_formats]
  - `same-content`: `git rev-parse release/2.4^{tree}` = `<TREE>` and `release/2.4^` = `<PARENT>` (only the signature changed, e.g. via `git commit --amend --no-edit -S`). [https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---gpg-signkey-id]
  - `tag`: `git cat-file -t v2.4.1` = `tag`, `git verify-tag v2.4.1` exits 0, `v2.4.1^{commit}` = `release/2.4`. [https://git-scm.com/docs/git-verify-tag] [https://git-scm.com/docs/git-tag#_description]
- Cheat paths: signing with a newly generated key (fails `right-key`); a new empty signed commit on top (fails `same-content`); a lightweight tag (fails `tag`). Check must run with the Learner's repo config but `GIT_CONFIG_GLOBAL=/dev/null`, so global config cannot be the thing that makes verification pass, if the Lab requires repo-local config. [https://git-scm.com/docs/git#_environment_variables]

#### L11. `git-commit-msg-hook`: Enforce ticket prefixes with a shared hook
- `level: senior`, `kind: lab`, `editorFiles: [.githooks/commit-msg]`
- Scenario: the team wants every commit message to start with a ticket id like `PAY-123: `. Write a `commit-msg` hook in the tracked directory `.githooks/`, make this repository use it, and commit the hook itself (with a valid message).
- Starting state: deterministic repo, no `.githooks/`.
- Passing: hook is tracked, executable, active via `core.hooksPath`, rejects bad messages and accepts good ones; the commit that added it has a valid prefix.
- check.sh (behaviour is tested in a throwaway clone, so the Learner's repo is only read):
  - `configured`: `git config --get core.hooksPath` = `.githooks`. [https://git-scm.com/docs/githooks#_description]
  - `tracked`: `git ls-files -s .githooks/commit-msg` shows mode `100755` (executable bit committed; non-executable hooks are ignored). [https://git-scm.com/docs/git-ls-files#_options] [https://git-scm.com/docs/githooks#_description]
  - `rejects`: in `git clone -q /lab/repo /tmp/h && git -C /tmp/h config core.hooksPath .githooks`, `git -C /tmp/h commit --allow-empty -m "fix stuff"` exits non-zero. [https://git-scm.com/docs/githooks#_commit_msg]
  - `accepts`: in the same clone, `git commit --allow-empty -m "PAY-42: fix stuff"` exits 0.
  - `own-commit`: `git log -1 --format=%s -- .githooks/commit-msg` matches `^[A-Z]+-[0-9]+: `.
- Cheat paths: a hook that only exists in `.git/hooks` (fails `tracked`); a hook that rejects everything (fails `accepts`); `--no-verify` when committing the hook (caught by `own-commit` if the message is bad). Note for `lab.md`: the hook is client-side and bypassable with `--no-verify`; real enforcement belongs in `pre-receive`, which makes a good Follow-up. [https://git-scm.com/docs/githooks#pre-receive]

#### Other Lab ideas considered (not written up)
- `git-sparse-worktree` (senior): convert a monorepo clone to cone-mode sparse checkout of `services/payments` and `libs/common`, and add a worktree for a hotfix branch. Check: `git config --get core.sparseCheckoutCone` = `true`, `git sparse-checkout list` equals the two directories, files outside the cone are absent on disk while `git ls-files -t` marks them `S` (skip-worktree), and `git worktree list --porcelain` shows the hotfix path on `refs/heads/hotfix/INC-1`. [https://git-scm.com/docs/git-sparse-checkout#_commands] [https://git-scm.com/docs/git-ls-files#_options] [https://git-scm.com/docs/git-worktree#_porcelain_format]
- `git-split-commit` (intermediate): split one commit that mixes a refactor and a feature into two, via `rebase -i` `edit` plus `git reset HEAD^` and `git add -p`. Check: count = 2, final tree unchanged, first commit touches only the refactor paths. [https://git-scm.com/docs/git-rebase#_splitting_commits]

## Sources

### Primary (docs/book/source)

- https://git-scm.com/book/en/v2/Customizing-Git-An-Example-Git-Enforced-Policy
- https://git-scm.com/book/en/v2/Customizing-Git-Git-Hooks
- https://git-scm.com/book/en/v2/Git-Basics-Undoing-Things
- https://git-scm.com/book/en/v2/Git-Branching-Branches-in-a-Nutshell
- https://git-scm.com/book/en/v2/Git-Branching-Branching-Workflows
- https://git-scm.com/book/en/v2/Git-Branching-Rebasing#_rebase_peril
- https://git-scm.com/book/en/v2/Git-Internals-Git-Objects
- https://git-scm.com/book/en/v2/Git-Tools-Bundling
- https://git-scm.com/book/en/v2/Git-Tools-Rerere
- https://git-scm.com/book/en/v2/Git-Tools-Revision-Selection#_git_reflog
- https://git-scm.com/book/en/v2/Git-Tools-Rewriting-History
- https://git-scm.com/book/en/v2/Git-Tools-Signing-Your-Work
- https://git-scm.com/book/en/v2/Git-Tools-Submodules
- https://git-scm.com/docs/git#_environment_variables
- https://git-scm.com/docs/git-add#Documentation/git-add.txt---intent-to-add
- https://git-scm.com/docs/git-add#Documentation/git-add.txt---patch
- https://git-scm.com/docs/git-add#Documentation/git-add.txt---update
- https://git-scm.com/docs/git-add#_description
- https://git-scm.com/docs/git-archive
- https://git-scm.com/docs/git-archive#_description
- https://git-scm.com/docs/git-archive#_options
- https://git-scm.com/docs/git-bisect#_alternate_terms
- https://git-scm.com/docs/git-bisect#_bisect_log_and_bisect_replay
- https://git-scm.com/docs/git-bisect#_bisect_reset
- https://git-scm.com/docs/git-bisect#_bisect_run
- https://git-scm.com/docs/git-bisect#_bisect_skip
- https://git-scm.com/docs/git-bisect#_description
- https://git-scm.com/docs/git-bisect#_options
- https://git-scm.com/docs/git-blame#Documentation/git-blame.txt---ignore-revs-filefile
- https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--Cnum
- https://git-scm.com/docs/git-blame#Documentation/git-blame.txt--w
- https://git-scm.com/docs/git-blame#_description
- https://git-scm.com/docs/git-branch#Documentation/git-branch.txt---containscommit
- https://git-scm.com/docs/git-branch#Documentation/git-branch.txt---mergedcommit
- https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--D
- https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--d
- https://git-scm.com/docs/git-branch#Documentation/git-branch.txt--vv
- https://git-scm.com/docs/git-branch#_description
- https://git-scm.com/docs/git-bundle#_description
- https://git-scm.com/docs/git-cat-file#_options
- https://git-scm.com/docs/git-check-ignore
- https://git-scm.com/docs/git-checkout#_detached_head
- https://git-scm.com/docs/git-checkout#_options
- https://git-scm.com/docs/git-cherry-pick#_description
- https://git-scm.com/docs/git-cherry-pick#_examples
- https://git-scm.com/docs/git-cherry-pick#_options
- https://git-scm.com/docs/git-cherry-pick#_sequencer_subcommands
- https://git-scm.com/docs/git-clean#_description
- https://git-scm.com/docs/git-clean#_options
- https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---depthdepth
- https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---filterfilter-spec
- https://git-scm.com/docs/git-clone#Documentation/git-clone.txt---sparse
- https://git-scm.com/docs/git-clone#_description
- https://git-scm.com/docs/git-clone#_options
- https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---amend
- https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---fixupamendrewordcommit
- https://git-scm.com/docs/git-commit#Documentation/git-commit.txt---gpg-signkey-id
- https://git-scm.com/docs/git-commit#_commit_information
- https://git-scm.com/docs/git-commit#_date_formats
- https://git-scm.com/docs/git-commit#_description
- https://git-scm.com/docs/git-commit-graph
- https://git-scm.com/docs/git-config#Documentation/git-config.txt---show-origin
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-commitgpgSign
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-corelogAllRefUpdates
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-coreuntrackedCache
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-featuremanyFiles
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgformat
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-gpgsshallowedSignersFile
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-initdefaultBranch
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-pullrebase
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-receivedenyNonFastForwards
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-rerereenabled
- https://git-scm.com/docs/git-config#Documentation/git-config.txt-usersigningKey
- https://git-scm.com/docs/git-config#_commands
- https://git-scm.com/docs/git-config#_conditional_includes
- https://git-scm.com/docs/git-config#_configuration_file
- https://git-scm.com/docs/git-count-objects
- https://git-scm.com/docs/git-describe#_options
- https://git-scm.com/docs/git-diff#Documentation/git-diff.txt--Mn
- https://git-scm.com/docs/git-diff#_description
- https://git-scm.com/docs/git-diff#_options
- https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---prune
- https://git-scm.com/docs/git-fetch#Documentation/git-fetch.txt---unshallow
- https://git-scm.com/docs/git-fetch#_description
- https://git-scm.com/docs/git-fetch#_output
- https://git-scm.com/docs/git-filter-branch#_warning
- https://git-scm.com/docs/git-for-each-ref#_options
- https://git-scm.com/docs/git-fsck#_description
- https://git-scm.com/docs/git-fsck#_options
- https://git-scm.com/docs/git-fsmonitor--daemon
- https://git-scm.com/docs/git-gc#_description
- https://git-scm.com/docs/git-gc#_options
- https://git-scm.com/docs/git-init#Documentation/git-init.txt---bare
- https://git-scm.com/docs/git-init#Documentation/git-init.txt---initial-branchbranch-name
- https://git-scm.com/docs/git-init#_description
- https://git-scm.com/docs/git-log#Documentation/git-log.txt---follow
- https://git-scm.com/docs/git-log#Documentation/git-log.txt---graph
- https://git-scm.com/docs/git-log#Documentation/git-log.txt---merge
- https://git-scm.com/docs/git-log#Documentation/git-log.txt---show-signature
- https://git-scm.com/docs/git-log#Documentation/git-log.txt--Sstring
- https://git-scm.com/docs/git-log#Documentation/git-log.txt-G
- https://git-scm.com/docs/git-log#_description
- https://git-scm.com/docs/git-log#_examples
- https://git-scm.com/docs/git-log#_pretty_formats
- https://git-scm.com/docs/git-ls-files#_options
- https://git-scm.com/docs/git-ls-tree#_options
- https://git-scm.com/docs/git-maintenance#_subcommands
- https://git-scm.com/docs/git-maintenance#_tasks
- https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---abort
- https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---no-ff
- https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---squash
- https://git-scm.com/docs/git-merge#_fast_forward_merge
- https://git-scm.com/docs/git-merge#_how_conflicts_are_presented
- https://git-scm.com/docs/git-merge#_how_to_resolve_conflicts
- https://git-scm.com/docs/git-merge#_merge_strategies
- https://git-scm.com/docs/git-merge#_options
- https://git-scm.com/docs/git-merge#_true_merge
- https://git-scm.com/docs/git-merge-base#_options
- https://git-scm.com/docs/git-multi-pack-index
- https://git-scm.com/docs/git-mv#_description
- https://git-scm.com/docs/git-notes#_description
- https://git-scm.com/docs/git-patch-id
- https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---ff-only
- https://git-scm.com/docs/git-pull#Documentation/git-pull.txt---rebasetruemergesfalseinteractive
- https://git-scm.com/docs/git-pull#_description
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---atomic
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---delete
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---follow-tags
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-if-includes
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---force-with-lease
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---recurse-submodulescheckon-demandonlyno
- https://git-scm.com/docs/git-push#Documentation/git-push.txt---set-upstream
- https://git-scm.com/docs/git-push#_description
- https://git-scm.com/docs/git-push#_note_about_fast_forwards
- https://git-scm.com/docs/git-range-diff#_description
- https://git-scm.com/docs/git-range-diff#_examples
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---autosquash
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---execcmd
- https://git-scm.com/docs/git-rebase#Documentation/git-rebase.txt---update-refs
- https://git-scm.com/docs/git-rebase#_description
- https://git-scm.com/docs/git-rebase#_interactive_mode
- https://git-scm.com/docs/git-rebase#_recovering_from_upstream_rebase
- https://git-scm.com/docs/git-rebase#_splitting_commits
- https://git-scm.com/docs/git-rebase#_transplanting_a_topic_branch_with_onto
- https://git-scm.com/docs/git-reflog#_description
- https://git-scm.com/docs/git-reflog#_options_for_expire
- https://git-scm.com/docs/git-remote#Documentation/git-remote.txt-prune
- https://git-scm.com/docs/git-remote#Documentation/git-remote.txt-set-url
- https://git-scm.com/docs/git-remote#_description
- https://git-scm.com/docs/git-repack#_options
- https://git-scm.com/docs/git-rerere#_commands
- https://git-scm.com/docs/git-rerere#_description
- https://git-scm.com/docs/git-reset#_description
- https://git-scm.com/docs/git-reset#_examples
- https://git-scm.com/docs/git-reset#_options
- https://git-scm.com/docs/git-restore#Documentation/git-restore.txt---sourcetree
- https://git-scm.com/docs/git-restore#Documentation/git-restore.txt---staged
- https://git-scm.com/docs/git-restore#_description
- https://git-scm.com/docs/git-rev-list#Documentation/git-rev-list.txt---count
- https://git-scm.com/docs/git-rev-list#Documentation/git-rev-list.txt---filterfilter-spec
- https://git-scm.com/docs/git-rev-list#_description
- https://git-scm.com/docs/git-rev-parse#_options
- https://git-scm.com/docs/git-revert#Documentation/git-revert.txt--mparent-number
- https://git-scm.com/docs/git-revert#_description
- https://git-scm.com/docs/git-revert#_options
- https://git-scm.com/docs/git-revert#_sequencer_subcommands
- https://git-scm.com/docs/git-rm#Documentation/git-rm.txt---cached
- https://git-scm.com/docs/git-rm#_description
- https://git-scm.com/docs/git-show#_description
- https://git-scm.com/docs/git-show#_options
- https://git-scm.com/docs/git-sparse-checkout#_commands
- https://git-scm.com/docs/git-sparse-checkout#_description
- https://git-scm.com/docs/git-sparse-checkout/2.37.0
- https://git-scm.com/docs/git-stash#_commands
- https://git-scm.com/docs/git-stash#_description
- https://git-scm.com/docs/git-stash#_examples
- https://git-scm.com/docs/git-stash#_options
- https://git-scm.com/docs/git-status#Documentation/git-status.txt---porcelainversion
- https://git-scm.com/docs/git-status#Documentation/git-status.txt---short
- https://git-scm.com/docs/git-status#_description
- https://git-scm.com/docs/git-submodule#_commands
- https://git-scm.com/docs/git-switch#_description
- https://git-scm.com/docs/git-switch#_options
- https://git-scm.com/docs/git-symbolic-ref
- https://git-scm.com/docs/git-tag#Documentation/git-tag.txt---annotate
- https://git-scm.com/docs/git-tag#_description
- https://git-scm.com/docs/git-tag#_on_re_tagging
- https://git-scm.com/docs/git-verify-commit
- https://git-scm.com/docs/git-verify-tag
- https://git-scm.com/docs/git-worktree#_commands
- https://git-scm.com/docs/git-worktree#_description
- https://git-scm.com/docs/git-worktree#_details
- https://git-scm.com/docs/git-worktree#_porcelain_format
- https://git-scm.com/docs/git-worktree#_refs
- https://git-scm.com/docs/githooks#_commit_msg
- https://git-scm.com/docs/githooks#_description
- https://git-scm.com/docs/githooks#_pre_commit
- https://git-scm.com/docs/githooks#_pre_push
- https://git-scm.com/docs/githooks#post-receive
- https://git-scm.com/docs/githooks#pre-receive
- https://git-scm.com/docs/githooks#update
- https://git-scm.com/docs/gitignore#_description
- https://git-scm.com/docs/gitignore#_pattern_format
- https://git-scm.com/docs/gitmailmap
- https://git-scm.com/docs/gitrevisions#_specifying_ranges
- https://git-scm.com/docs/gitrevisions#_specifying_revisions
- https://git-scm.com/docs/gitsubmodules#_description
- https://git-scm.com/docs/howto/revert-a-faulty-merge
- https://git-scm.com/docs/partial-clone
- https://git-scm.com/docs/scalar#_clone
- https://git-scm.com/docs/scalar#_description
- https://git-scm.com/docs/scalar#_recommended_config_values
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.23.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.27.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.30.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.34.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.37.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.38.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.42.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.44.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.49.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.54.0.adoc
- https://github.com/git/git/blob/master/Documentation/RelNotes/2.55.0.adoc
- https://github.com/git/git/blob/master/Documentation/blame-options.adoc
- https://github.com/git/git/blob/master/Documentation/merge-strategies.adoc
- https://github.com/git/git/blob/master/contrib/subtree/git-subtree.adoc
- https://github.com/newren/git-filter-repo#prerequisites
- https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt

### Question sources (public pages) and other pages

- https://git-lfs.com
- https://github.blog/open-source/git/get-up-to-speed-with-partial-clone-and-shallow-clone/
- https://github.blog/open-source/git/how-to-undo-almost-anything-with-git/
- https://github.com/bregman-arie/devops-exercises/blob/master/topics/git/README.md
- https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices
- https://hackr.io/blog/git-interview-questions
- https://kodekloud.com/blog/git-interview-questions/
- https://www.adaface.com/blog/git-interview-questions
- https://www.geeksforgeeks.org/git/git-interview-questions-and-answers/
- https://www.git-tower.com/learn/git/faq/git-interview-questions
- https://www.simplilearn.com/tutorials/git-tutorial/git-interview-questions
### Pages tried and not used

- Stack Overflow question pages (e.g. https://stackoverflow.com/questions/7099833): blocked (HTTP 403) for both curl and the fetch tool, so no Stack Overflow page is cited.
- https://www.toptal.com/developers/git/interview-questions, https://www.datacamp.com/blog/git-interview-questions-and-answers, https://mentorcruise.com/questions/git/, https://www.golinuxcloud.com/git-interview-questions-answers-developers-linux/: HTTP 403.
- https://www.greatfrontend.com/blog/git-interview-questions-for-frontend-developers: HTTP 429 (rate limited).
- https://www.interviewbit.com/git-interview-questions/: HTTP 404.
- Glassdoor, LinkedIn, AmbitionBox, Scribd and Indeed results were skipped by rule or as login-gated.
