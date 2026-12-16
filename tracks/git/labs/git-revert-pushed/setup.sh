#!/bin/sh
# Five commits on main, the bad one third, all pushed to a bare origin.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q --bare -b main /srv/origin.git
git init -q -b main /lab
cd /lab
cat > config.yaml <<'CONF'
upstream:
  url: https://payments.example.com
  timeout: 300ms
  retries: 3

server:
  port: 8080
  workers: 4

logging:
  format: json
  level: info
CONF
printf '# checkout-api\n' > README.md
git add . && c -m "Add checkout-api config"
printf '\nHealth check: GET /health\n' >> README.md && c -am "Document the health check"
sed -i 's/timeout: 300ms/timeout: 1s/' config.yaml && c -am "Bump upstream timeout to 1s"
printf 'Metrics: GET /metrics\n' >> README.md && c -am "Document the metrics endpoint"
sed -i 's/level: info/level: warn/' config.yaml && c -am "Log at warn level in production"
git remote add origin /srv/origin.git
git push -q -u origin main
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
