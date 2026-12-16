#!/bin/sh
# main and feature/rate-limit edit the same lines of nginx.conf, then the merge stops on the conflict.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q -b main /lab
cd /lab
cat > nginx.conf <<'CONF'
events {
    worker_connections 1024;
}

http {
    server {
        listen 80;
        location /api/ {
            proxy_pass http://app:8000;
        }
    }
}
CONF
git add nginx.conf
c -m "Add nginx front proxy"

git switch -q -c feature/rate-limit
sed -i -e 's|^http {|http {\n    limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;\n|' \
  -e 's|^            proxy_pass http://app:8000;|            limit_req zone=api burst=20;\n            proxy_pass http://app:8000;|' nginx.conf
c -am "Rate-limit /api/ to 10 requests a second"

git switch -q main
sed -i -e 's/worker_connections 1024/worker_connections 2048/' -e 's|proxy_pass http://app:8000;|proxy_pass http://app:8080;|' nginx.conf
c -am "Move the app to port 8080 and raise worker_connections"

git merge -q --no-edit feature/rate-limit >/dev/null 2>&1 && { echo "setup: the merge did not conflict" >&2; exit 1; }
git rev-parse -q --verify MERGE_HEAD >/dev/null
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
