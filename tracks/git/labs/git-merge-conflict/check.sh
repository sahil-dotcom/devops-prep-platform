#!/bin/sh
# Reads the repository in /lab. Every run prints the same three ids.
r() { m=$(printf %s "$4" | tr -d '"\\\t\n'); echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${m:+,\"message\":\"$m\"}${5:+,\"file\":\"$5\"}}"; }
# From setup.sh, whose fixed dates make these the same on every run.
MAIN=7bfd6c0ae9a5dd2f35a339adf38b811fd02d21b2 FEATURE=2426c4b80703c9f6ed92076a277025bc2f95960a
T_MERGED="main has a merge commit of the old main and feature/rate-limit" T_RESOLVED="No conflict markers, nothing unmerged" T_CONTENT="The committed nginx.conf keeps both changes"
cd /lab
if git rev-parse -q --verify MERGE_HEAD >/dev/null; then r merged "$T_MERGED" false "the merge is still in progress: git add the resolved file, then git commit"
elif [ "$(git rev-parse -q --verify main^1)" = $MAIN ] && [ "$(git rev-parse -q --verify main^2)" = $FEATURE ]; then r merged "$T_MERGED" true
elif git merge-base --is-ancestor $FEATURE main 2>/dev/null; then r merged "$T_MERGED" false "feature/rate-limit is in main, but main's tip is not that merge commit: make the merge the last commit"
else r merged "$T_MERGED" false "main's tip has parents $(git log -1 --format=%p main): want the old main and feature/rate-limit (was the merge aborted?)"
fi

committed=$(git show main:nginx.conf 2>/dev/null)
if [ -n "$(git ls-files -u)" ]; then r resolved "$T_RESOLVED" false "unmerged: $(git ls-files -u | awk '{print $4}' | sort -u | tr '\n' ' ')" nginx.conf
elif printf '%s\n' "$committed" | grep -qE '^(<<<<<<<|=======|>>>>>>>)'; then r resolved "$T_RESOLVED" false "the committed nginx.conf still has conflict markers" nginx.conf
else r resolved "$T_RESOLVED" true
fi

missing=
for want in 'proxy_pass http://app:8080;' 'worker_connections 2048;' 'limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;' 'limit_req zone=api burst=20;'; do
  printf '%s\n' "$committed" | grep -qF "$want" || missing="$missing $want"
done
if printf '%s\n' "$committed" | grep -qF 'app:8000'; then r content "$T_CONTENT" false "the committed nginx.conf still points at app:8000" nginx.conf
elif [ -z "$missing" ]; then r content "$T_CONTENT" true
else r content "$T_CONTENT" false "the committed nginx.conf is missing:$missing" nginx.conf
fi
exit 0
