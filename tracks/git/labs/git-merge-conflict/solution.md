Edit `nginx.conf` so both sides survive, then conclude the merge:

```nginx
        location /api/ {
            limit_req zone=api burst=20;
            proxy_pass http://app:8080;
        }
```

```sh
git add nginx.conf      # marks the conflict resolved
git commit --no-edit    # or git merge --continue: makes the merge commit
```

- Git merged the non-overlapping hunks itself: the new `worker_connections` and the `limit_req_zone` line are already in the file. It stopped only where both branches changed the same lines.
- `git checkout --ours` or `--theirs` takes one whole side and would drop a change. That is the wrong tool when both are wanted.
- `git merge --abort` returns to before the merge. Re-making the change as an ordinary commit loses the record that `feature/rate-limit` was merged, so later merges of that branch would conflict again.
- Before committing, `git diff --cached` shows exactly what the merge commit adds to `main`.
