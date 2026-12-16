# Finish a merge that stopped on a conflict

`/lab` is the repository for an nginx front proxy. Someone ran `git merge feature/rate-limit` on `main`, and Git stopped with a conflict in `nginx.conf`:

- `main` moved the app to port `8080` and raised `worker_connections` to `2048`
- `feature/rate-limit` added a `limit_req_zone` and a `limit_req` line to rate-limit the API

Both changes are wanted. Finish the merge so that:

- `main` has a **merge commit** whose parents are the old `main` and `feature/rate-limit`
- the committed `nginx.conf` has `proxy_pass http://app:8080;`, `worker_connections 2048;` and both rate-limit lines
- no conflict markers are left, and nothing is unmerged

`nginx.conf` is open in the editor, conflict markers and all.

Useful commands: `git status`, `git diff`, `git log --oneline --graph --all`, `git add`, `git commit`.
